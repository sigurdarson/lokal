import Foundation
import Testing

@testable import LokalCore

@Suite("LAN address")
struct LANAddressTests {
    private let interfaces: [LANAddress.Interface] = [
        .init(name: "lo0", address: "127.0.0.1", isIPv4: true, isLoopback: true),
        .init(name: "utun3", address: "100.64.0.7", isIPv4: true),
        .init(name: "en0", address: "fe80::1", isIPv4: false),
        .init(name: "bridge100", address: "192.168.64.1", isIPv4: true),
        .init(name: "en7", address: "10.0.0.5", isIPv4: true),
        .init(name: "en0", address: "192.168.1.23", isIPv4: true),
    ]

    private func entry(_ address: ListeningSocket.BoundAddress, port: UInt16 = 5173) -> PortEntry {
        PortEntry(
            socket: ListeningSocket(pid: 1, port: port, family: .ipv4, address: address),
            process: ProcessDetails(pid: 1, name: "node"))
    }

    @Test("Prefers the lowest-numbered en interface over tunnels and bridges")
    func preferred() {
        #expect(LANAddress.preferred(from: interfaces) == "192.168.1.23")
    }

    @Test("Skips down, link-local and tunnel interfaces")
    func skips() {
        let only: [LANAddress.Interface] = [
            .init(name: "en0", address: "192.168.1.23", isIPv4: true, isUp: false),
            .init(name: "en1", address: "169.254.3.4", isIPv4: true),
            .init(name: "utun0", address: "10.8.0.2", isIPv4: true),
        ]
        #expect(LANAddress.preferred(from: only) == nil)
    }

    @Test("Phone URL uses the LAN address for all-interface servers only")
    func phoneURL() {
        #expect(
            LANAddress.phoneURL(for: entry(.any), interfaces: interfaces)?.absoluteString
                == "http://192.168.1.23:5173")
        #expect(LANAddress.phoneURL(for: entry(.loopback), interfaces: interfaces) == nil)
        #expect(
            LANAddress.phoneURL(for: entry(.specific("10.0.0.5")), interfaces: interfaces)?.absoluteString
                == "http://10.0.0.5:5173")
    }

    @Test("No phone URL for services that do not open in a browser")
    func nonWeb() {
        let postgres = ServiceMatch(service: ServiceCatalog.bundled.service(id: "postgres")!, confidence: .high)
        let entry = PortEntry(
            socket: ListeningSocket(pid: 1, port: 5432, family: .ipv4, address: .any),
            process: ProcessDetails(pid: 1, name: "postgres"), service: postgres)
        #expect(LANAddress.phoneURL(for: entry, interfaces: interfaces) == nil)
    }
}
