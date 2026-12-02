import Darwin
import Foundation

/// Finds the address other devices on the local network can use to reach this Mac.
/// Reads interface addresses with `getifaddrs`; nothing is sent anywhere.
public enum LANAddress {
    public struct Interface: Sendable, Hashable {
        public let name: String
        public let address: String
        public let isIPv4: Bool
        public let isUp: Bool
        public let isLoopback: Bool

        public init(name: String, address: String, isIPv4: Bool, isUp: Bool = true, isLoopback: Bool = false) {
            self.name = name
            self.address = address
            self.isIPv4 = isIPv4
            self.isUp = isUp
            self.isLoopback = isLoopback
        }
    }

    /// The URL a phone on the same network would open for this entry, or nil when the server is only
    /// reachable from this Mac, is not a web server, or there is no usable network address.
    public static func phoneURL(for entry: PortEntry, interfaces: [Interface] = currentInterfaces()) -> URL? {
        guard entry.opensInBrowser, let scheme = entry.url.scheme?.lowercased(), scheme == "http" || scheme == "https"
        else { return nil }
        let host: String
        switch entry.socket.address {
        case .loopback:
            return nil
        case .specific(let address):
            guard !address.contains(":") else { return nil }
            host = address
        case .any:
            guard let preferred = preferred(from: interfaces) else { return nil }
            host = preferred
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.port = Int(entry.port)
        components.path = entry.url.path()
        return components.url
    }

    /// Prefers an up, non-loopback IPv4 address on a physical interface (`en*`, Wi-Fi or Ethernet), in interface
    /// order, then any other up IPv4 address that is not link-local or a tunnel. IPv6 is skipped: phones type
    /// and scan IPv4 addresses far more reliably.
    public static func preferred(from interfaces: [Interface]) -> String? {
        let candidates = interfaces.filter {
            $0.isIPv4 && $0.isUp && !$0.isLoopback && !$0.address.hasPrefix("169.254.")
                && !tunnelPrefixes.contains(where: $0.name.hasPrefix)
        }
        let physical = candidates.filter { $0.name.hasPrefix("en") }
            .sorted { interfaceNumber($0.name) < interfaceNumber($1.name) }
        return (physical.first ?? candidates.first)?.address
    }

    static let tunnelPrefixes = ["utun", "ipsec", "ppp", "gif", "stf", "awdl", "llw", "bridge", "anpi", "ap"]

    private static func interfaceNumber(_ name: String) -> Int {
        Int(name.drop { !$0.isNumber }) ?? .max
    }

    public static func currentInterfaces() -> [Interface] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [] }
        defer { freeifaddrs(head) }

        var result: [Interface] = []
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            guard let address = entry.ifa_addr else { continue }
            let family = Int32(address.pointee.sa_family)
            guard family == AF_INET || family == AF_INET6 else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let length = socklen_t(family == AF_INET ? MemoryLayout<sockaddr_in>.size : MemoryLayout<sockaddr_in6>.size)
            guard getnameinfo(address, length, &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else {
                continue
            }
            let flags = Int32(entry.ifa_flags)
            let bytes = host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
            result.append(
                Interface(
                    name: String(cString: entry.ifa_name),
                    address: String(decoding: bytes, as: UTF8.self),
                    isIPv4: family == AF_INET,
                    isUp: flags & IFF_UP != 0 && flags & IFF_RUNNING != 0,
                    isLoopback: flags & IFF_LOOPBACK != 0
                ))
        }
        return result
    }
}
