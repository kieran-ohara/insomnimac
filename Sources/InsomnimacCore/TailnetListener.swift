import Darwin
import Foundation
import Network
import Synchronization

public final class TailnetListener: Sendable {
    private static let addressCheckInterval: DispatchTimeInterval = .seconds(5)
    private static let requestTimeLimit: DispatchTimeInterval = .seconds(5)

    private let sleepHold: SleepHold
    private let port: UInt16
    private let bindAddress: @Sendable () -> TailnetAddress?
    private let queue = DispatchQueue(label: "insomnimac.listener")
    private let listening = Mutex<Listening?>(nil)
    private let addressCheck: DispatchSourceTimer
    private let started = Mutex(false)

    private struct Listening {
        let address: TailnetAddress
        let port: UInt16
        let source: DispatchSourceRead
    }

    public init(sleepHold: SleepHold, port: UInt16, bindAddress: @escaping @Sendable () -> TailnetAddress?) {
        self.sleepHold = sleepHold
        self.port = port
        self.bindAddress = bindAddress
        addressCheck = DispatchSource.makeTimerSource(queue: queue)
    }

    public var boundPort: UInt16? {
        listening.withLock { $0?.port }
    }

    // Listening ends when the listener is no longer referenced.
    deinit {
        addressCheck.cancel()
        // Dispatch crashes on releasing a source that was never resumed.
        if !started.withLock({ $0 }) {
            addressCheck.resume()
        }
        stopListening()
    }

    public func start() {
        let first = started.withLock { started in
            let first = !started
            started = true
            return first
        }
        guard first else {
            return
        }
        addressCheck.schedule(deadline: .now(), repeating: Self.addressCheckInterval)
        addressCheck.setEventHandler { [weak self] in self?.followTheTailscaleAddress() }
        addressCheck.resume()
    }

    private func followTheTailscaleAddress() {
        let wanted = bindAddress()
        let current = listening.withLock { $0?.address }
        guard wanted != current else {
            return
        }
        stopListening()
        if let wanted {
            listen(on: wanted)
        }
    }

    private func stopListening() {
        listening.withLock {
            $0?.source.cancel()
            $0 = nil
        }
    }

    private func listen(on address: TailnetAddress) {
        guard let socket = ListeningSocket(address: address, port: port) else {
            return
        }
        let source = DispatchSource.makeReadSource(fileDescriptor: socket.descriptor, queue: queue)
        source.setEventHandler { [weak self] in self?.acceptWaiting(on: socket.descriptor) }
        source.setCancelHandler { close(socket.descriptor) }
        listening.withLock { $0 = Listening(address: address, port: socket.port, source: source) }
        source.resume()
    }

    private func acceptWaiting(on descriptor: Int32) {
        while true {
            var peer = sockaddr_in()
            var length = socklen_t(MemoryLayout<sockaddr_in>.size)
            let connection = withUnsafeMutablePointer(to: &peer) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { accept(descriptor, $0, &length) }
            }
            guard connection >= 0 else {
                if errno != EAGAIN && errno != EINTR && errno != ECONNABORTED {
                    // The next address check listens again.
                    stopListening()
                }
                return
            }
            guard TailnetAddress.isTailscale(peer.sin_addr), Exchange.prepare(connection) else {
                close(connection)
                continue
            }
            let exchange = Exchange(connection: connection, queue: queue) { method, path in
                self.answer(method: method, path: path)
            }
            exchange.start(timeLimit: Self.requestTimeLimit)
        }
    }

    private func answer(method: Substring, path: Substring) -> Data {
        guard path == "/hold" || path == "/release" else {
            return Self.response(404, "Not Found")
        }
        guard method == "POST" else {
            return Self.response(405, "Method Not Allowed")
        }
        if path == "/release" {
            return Self.response(200, "OK", body: sleepHold.release() ? "Released" : "No hold")
        }
        let now = Date()
        guard let endsAt = try? sleepHold.hold(now: now) else {
            return Self.response(500, "Internal Server Error", body: "Could not hold")
        }
        return Self.response(200, "OK", body: "Held until \(Self.describe(endsAt, from: now))")
    }

    private static func describe(_ endsAt: Date, from now: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: endsAt)
        return Calendar.current.isDate(endsAt, inSameDayAs: now) ? time : "\(time) tomorrow"
    }

    private static func response(_ status: Int, _ reason: String, body: String = "") -> Data {
        let bodyData = Data(body.utf8)
        let head = [
            "HTTP/1.1 \(status) \(reason)",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(bodyData.count)",
            "Connection: close",
            "",
            "",
        ].joined(separator: "\r\n")
        return Data(head.utf8) + bodyData
    }
}

private struct ListeningSocket {
    let descriptor: Int32
    let port: UInt16

    init?(address: TailnetAddress, port: UInt16) {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            return nil
        }
        var local = sockaddr_in()
        local.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        local.sin_family = sa_family_t(AF_INET)
        local.sin_port = port.bigEndian
        withUnsafeMutableBytes(of: &local.sin_addr) { $0.copyBytes(from: address.ipv4.rawValue) }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        var reuse: Int32 = 1
        // macOS accepts a packet for any local address on any interface;
        // binding to the Tailscale interface refuses one that arrives on
        // another.
        var interface = if_nametoindex(address.interface)
        let ready = interface != 0
            && setsockopt(descriptor, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size)) == 0
            && setsockopt(descriptor, IPPROTO_IP, IP_BOUND_IF, &interface, socklen_t(MemoryLayout<UInt32>.size)) == 0
            && withUnsafeMutablePointer(to: &local, {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    bind(descriptor, $0, length) == 0
                        && listen(descriptor, SOMAXCONN) == 0
                        && getsockname(descriptor, $0, &length) == 0
                }
            })
            && fcntl(descriptor, F_SETFL, O_NONBLOCK) == 0
        guard ready else {
            close(descriptor)
            return nil
        }
        self.descriptor = descriptor
        self.port = UInt16(bigEndian: local.sin_port)
    }
}

// One request and its reply on an accepted connection. Everything happens on
// the listener's queue, which is what makes it safe to share.
private final class Exchange: @unchecked Sendable {
    private static let requestSizeLimit = 8 * 1024
    private static let endOfHeaders = Data("\r\n\r\n".utf8)

    private let connection: Int32
    private let queue: DispatchQueue
    private let answer: (Substring, Substring) -> Data
    private var received = Data()
    private var unsent = Data()
    private var reader: DispatchSourceRead?
    private var writer: DispatchSourceWrite?
    private var sourcesNotYetCancelled = 0
    private var finished = false
    private var connectionClosed = false

    // A client that hangs up before the reply would otherwise raise SIGPIPE
    // on the write and stop the whole process.
    static func prepare(_ connection: Int32) -> Bool {
        var noSigPipe: Int32 = 1
        return setsockopt(connection, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size)) == 0
            && fcntl(connection, F_SETFL, O_NONBLOCK) == 0
    }

    init(connection: Int32, queue: DispatchQueue, answer: @escaping (Substring, Substring) -> Data) {
        self.connection = connection
        self.queue = queue
        self.answer = answer
    }

    func start(timeLimit: DispatchTimeInterval) {
        let reader = DispatchSource.makeReadSource(fileDescriptor: connection, queue: queue)
        reader.setEventHandler { self.readMore() }
        watch(reader)
        self.reader = reader
        queue.asyncAfter(deadline: .now() + timeLimit) { self.finish() }
        reader.resume()
    }

    // Cancelling a source completes later, and its descriptor must stay open
    // until it has, so the connection is closed after the last cancellation.
    private func watch(_ source: DispatchSourceProtocol) {
        sourcesNotYetCancelled += 1
        source.setCancelHandler {
            self.sourcesNotYetCancelled -= 1
            self.closeOnceFinished()
        }
    }

    private func readMore() {
        var buffer = [UInt8](repeating: 0, count: Self.requestSizeLimit)
        let count = read(connection, &buffer, buffer.count)
        guard count > 0 else {
            if count == 0 || errno != EAGAIN {
                finish()
            }
            return
        }
        received.append(contentsOf: buffer[..<count])
        if let headersEnd = received.prefix(Self.requestSizeLimit).range(of: Self.endOfHeaders) {
            reader?.cancel()
            reader = nil
            reply(to: received[..<headersEnd.lowerBound])
        } else if received.count >= Self.requestSizeLimit {
            finish()
        }
    }

    private func reply(to head: Data) {
        let lines = String(decoding: head, as: UTF8.self).split(separator: "\r\n", omittingEmptySubsequences: false)
        guard let requestLine = lines.first?.wholeMatch(of: /([A-Z]+) (\/[!-~]*) HTTP\/1\.1/),
              lines.dropFirst().allSatisfy({ $0.wholeMatch(of: /[!-9;-~]+:[^\r\n]*/) != nil })
        else {
            finish()
            return
        }
        unsent = answer(requestLine.1, requestLine.2)
        let writer = DispatchSource.makeWriteSource(fileDescriptor: connection, queue: queue)
        writer.setEventHandler { self.writeMore() }
        watch(writer)
        self.writer = writer
        writer.resume()
    }

    private func writeMore() {
        let count = unsent.withUnsafeBytes { write(connection, $0.baseAddress, $0.count) }
        if count > 0 {
            unsent.removeFirst(count)
        }
        if unsent.isEmpty || (count < 0 && errno != EAGAIN) {
            finish()
        }
    }

    private func finish() {
        guard !finished else {
            return
        }
        finished = true
        reader?.cancel()
        writer?.cancel()
        closeOnceFinished()
    }

    private func closeOnceFinished() {
        if finished && sourcesNotYetCancelled == 0 && !connectionClosed {
            connectionClosed = true
            close(connection)
        }
    }
}
