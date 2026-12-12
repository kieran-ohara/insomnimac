import Darwin
import Foundation
import Network
import Synchronization

public final class TailnetListener: Sendable {
    private static let rebindDelay: DispatchTimeInterval = .seconds(5)
    private static let requestTimeLimit: DispatchTimeInterval = .seconds(5)
    private static let requestSizeLimit = 8 * 1024
    private static let endOfHeaders = Data("\r\n\r\n".utf8)

    private let sleepHold: SleepHold
    private let port: UInt16
    private let bindAddress: @Sendable () -> IPv4Address?
    private let queue = DispatchQueue(label: "insomnimac.listener")
    private let listening = Mutex<(source: DispatchSourceRead?, port: UInt16?)>((nil, nil))

    public init(sleepHold: SleepHold, port: UInt16, bindAddress: @escaping @Sendable () -> IPv4Address?) {
        self.sleepHold = sleepHold
        self.port = port
        self.bindAddress = bindAddress
    }

    public var boundPort: UInt16? {
        listening.withLock { $0.port }
    }

    public func start() {
        queue.async { self.bind() }
    }

    public static func tailscaleAddress() -> IPv4Address? {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0 else {
            return nil
        }
        defer { freeifaddrs(interfaces) }
        var cursor = interfaces
        while let interface = cursor?.pointee {
            cursor = interface.ifa_next
            guard let address = interface.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }
            let inet = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
            if isTailscale(inet) {
                return IPv4Address(withUnsafeBytes(of: inet) { Data($0) })
            }
        }
        return nil
    }

    private func bind() {
        guard let address = bindAddress(), let socket = Self.listeningSocket(address: address, port: port) else {
            queue.asyncAfter(deadline: .now() + Self.rebindDelay) { self.bind() }
            return
        }
        let source = DispatchSource.makeReadSource(fileDescriptor: socket.descriptor, queue: queue)
        source.setEventHandler { self.acceptWaiting(on: socket.descriptor) }
        source.setCancelHandler { close(socket.descriptor) }
        listening.withLock { $0 = (source, socket.port) }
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
                    rebind()
                }
                return
            }
            guard Self.isTailscale(peer.sin_addr) else {
                close(connection)
                continue
            }
            serve(connection)
        }
    }

    private func rebind() {
        listening.withLock {
            $0.source?.cancel()
            $0 = (nil, nil)
        }
        queue.asyncAfter(deadline: .now() + Self.rebindDelay) { self.bind() }
    }

    private func serve(_ connection: Int32) {
        _ = fcntl(connection, F_SETFL, O_NONBLOCK)
        let source = DispatchSource.makeReadSource(fileDescriptor: connection, queue: queue)
        let received = Mutex(Data())
        source.setEventHandler {
            var buffer = [UInt8](repeating: 0, count: Self.requestSizeLimit)
            let count = read(connection, &buffer, buffer.count)
            guard count > 0 else {
                if count == 0 || errno != EAGAIN {
                    source.cancel()
                }
                return
            }
            let request = received.withLock {
                $0.append(contentsOf: buffer[..<count])
                return $0
            }
            if let headersEnd = request.range(of: Self.endOfHeaders) {
                self.respond(to: request[..<headersEnd.lowerBound], on: connection)
                source.cancel()
            } else if request.count >= Self.requestSizeLimit {
                source.cancel()
            }
        }
        source.setCancelHandler { close(connection) }
        queue.asyncAfter(deadline: .now() + Self.requestTimeLimit) { source.cancel() }
        source.resume()
    }

    private func respond(to head: Data, on connection: Int32) {
        let firstLine = String(decoding: head, as: UTF8.self).split(separator: "\r\n", maxSplits: 1).first ?? ""
        let requestLine = firstLine.split(separator: " ")
        guard requestLine.count == 3 else {
            return
        }
        let reply = answer(method: requestLine[0], path: requestLine[1])
        _ = fcntl(connection, F_SETFL, 0)
        _ = reply.withUnsafeBytes { write(connection, $0.baseAddress, $0.count) }
    }

    private func answer(method: Substring, path: Substring) -> Data {
        guard path == "/hold" else {
            return response(404, "Not Found")
        }
        guard method == "POST" else {
            return response(405, "Method Not Allowed")
        }
        let now = Date()
        return response(200, "OK", body: "Held until \(Self.describe(sleepHold.hold(now: now), from: now))")
    }

    private static func describe(_ endsAt: Date, from now: Date) -> String {
        let time = endsAt.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        return Calendar.current.isDate(endsAt, inSameDayAs: now) ? time : "\(time) tomorrow"
    }

    private func response(_ status: Int, _ reason: String, body: String = "") -> Data {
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

    private static func listeningSocket(address: IPv4Address, port: UInt16) -> (descriptor: Int32, port: UInt16)? {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            return nil
        }
        var reuse: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))
        var local = sockaddr_in()
        local.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        local.sin_family = sa_family_t(AF_INET)
        local.sin_port = port.bigEndian
        withUnsafeMutableBytes(of: &local.sin_addr) { $0.copyBytes(from: address.rawValue) }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let ready = withUnsafeMutablePointer(to: &local) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(descriptor, $0, length) == 0
                    && listen(descriptor, SOMAXCONN) == 0
                    && getsockname(descriptor, $0, &length) == 0
            }
        }
        guard ready, fcntl(descriptor, F_SETFL, O_NONBLOCK) == 0 else {
            close(descriptor)
            return nil
        }
        return (descriptor, UInt16(bigEndian: local.sin_port))
    }

    private static func isTailscale(_ address: in_addr) -> Bool {
        let bytes = withUnsafeBytes(of: address) { Array($0) }
        return bytes[0] == 100 && bytes[1] & 0xC0 == 64
    }
}
