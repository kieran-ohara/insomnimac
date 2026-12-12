import Darwin
import Network

// Sends raw bytes to the listener, for requests URLSession will not make.
struct RawClient {
    struct Failed: Error {
        let call: String
        let errno: Int32
    }

    let descriptor: Int32

    init(_ address: IPv4Address, _ port: UInt16) throws {
        descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            throw Failed(call: "socket", errno: errno)
        }
        var noSigPipe: Int32 = 1
        guard setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size)) == 0 else {
            close(descriptor)
            throw Failed(call: "setsockopt", errno: errno)
        }
        var remote = sockaddr_in()
        remote.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        remote.sin_family = sa_family_t(AF_INET)
        remote.sin_port = port.bigEndian
        withUnsafeMutableBytes(of: &remote.sin_addr) { $0.copyBytes(from: address.rawValue) }
        let connected = withUnsafePointer(to: &remote) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connected == 0 else {
            let error = errno
            close(descriptor)
            throw Failed(call: "connect", errno: error)
        }
    }

    func send(_ text: String) throws {
        var unsent = Array(text.utf8)[...]
        while !unsent.isEmpty {
            let count = unsent.withUnsafeBufferPointer { write(descriptor, $0.baseAddress, $0.count) }
            guard count > 0 else {
                throw Failed(call: "write", errno: errno)
            }
            unsent = unsent.dropFirst(count)
        }
    }

    // Everything the listener sends before it closes, or nil if it never closes.
    func reply() -> String? {
        var timeout = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var received = [UInt8]()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while true {
            let count = read(descriptor, &buffer, buffer.count)
            if count == 0 {
                close(descriptor)
                return String(decoding: received, as: UTF8.self)
            }
            if count < 0 {
                close(descriptor)
                return errno == ECONNRESET ? String(decoding: received, as: UTF8.self) : nil
            }
            received += buffer[..<count]
        }
    }

    func reset() {
        var linger = Darwin.linger(l_onoff: 1, l_linger: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_LINGER, &linger, socklen_t(MemoryLayout<Darwin.linger>.size))
        close(descriptor)
    }
}
