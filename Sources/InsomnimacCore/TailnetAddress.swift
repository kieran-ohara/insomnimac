import Darwin
import Foundation
import Network

public struct TailnetAddress: Sendable, Equatable {
    public let ipv4: IPv4Address
    public let interface: String

    public init(ipv4: IPv4Address, interface: String) {
        self.ipv4 = ipv4
        self.interface = interface
    }

    // The Mac's Tailscale IPv4 address, on the interface that also carries a
    // Tailscale IPv6 address. 100.64.0.0/10 alone is not enough to pick it
    // out: it is the carrier-grade NAT range, which other interfaces use too.
    public static func current() -> TailnetAddress? {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0 else {
            return nil
        }
        defer { freeifaddrs(interfaces) }
        var ipv4ByInterface: [String: in_addr] = [:]
        var tailscaleInterfaces: Set<String> = []
        var cursor = interfaces
        while let entry = cursor?.pointee {
            cursor = entry.ifa_next
            guard let address = entry.ifa_addr else {
                continue
            }
            let name = String(cString: entry.ifa_name)
            switch Int32(address.pointee.sa_family) {
            case AF_INET:
                let inet = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                if isTailscale(inet) {
                    ipv4ByInterface[name] = inet
                }
            case AF_INET6:
                let inet6 = address.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee.sin6_addr }
                if withUnsafeBytes(of: inet6, { $0.starts(with: tailscaleIPv6Prefix) }) {
                    tailscaleInterfaces.insert(name)
                }
            default:
                continue
            }
        }
        for name in tailscaleInterfaces.sorted() {
            if let inet = ipv4ByInterface[name], let ipv4 = IPv4Address(withUnsafeBytes(of: inet) { Data($0) }) {
                return TailnetAddress(ipv4: ipv4, interface: name)
            }
        }
        return nil
    }

    static func isTailscale(_ address: in_addr) -> Bool {
        let bytes = withUnsafeBytes(of: address) { Array($0) }
        return bytes[0] == 100 && bytes[1] & 0xC0 == 64
    }

    private static let tailscaleIPv6Prefix: [UInt8] = [0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0]
}
