import Foundation
import Testing

@testable import LokalCore

@Suite("HTTP probe")
struct HTTPProbeTests {
    @Test("Extracts and tidies the head title")
    func title() {
        let html = """
            <!doctype html><html><head>
              <meta charset="utf-8">
              <TITLE data-x="1">
                Lokal &amp; friends &#8212; &#x1F680; dev
              </TITLE>
            </head><body></body></html>
            """
        #expect(HTMLTitle.extract(from: html) == "Lokal & friends — 🚀 dev")
    }

    @Test("Ignores a title that only appears in the body, e.g. inside an SVG")
    func bodyTitle() {
        let html = "<html><head><meta charset=utf-8></head><body><svg><title>Icon</title></svg></body></html>"
        #expect(HTMLTitle.extract(from: html) == nil)
    }

    @Test("Missing, empty or unterminated titles give nil")
    func missing() {
        #expect(HTMLTitle.extract(from: "<html><body>hi</body></html>") == nil)
        #expect(HTMLTitle.extract(from: "<title>   </title>") == nil)
        #expect(HTMLTitle.extract(from: "<title>Never closed") == nil)
    }

    @Test("Unknown entities and stray ampersands are left alone")
    func entities() {
        #expect(HTMLTitle.decodeEntities("Tom & Jerry &bogus; &lt;3") == "Tom & Jerry &bogus; <3")
    }

    @Test("Long titles are truncated with an ellipsis")
    func truncation() {
        let long = String(repeating: "a", count: 500)
        let title = HTMLTitle.extract(from: "<title>\(long)</title>")
        #expect(title?.count == HTMLTitle.maximumLength)
        #expect(title?.hasSuffix("…") == true)
    }

    @Test("Only loopback http(s) URLs are probed")
    func canProbe() {
        #expect(HTTPProbe.canProbe(URL(string: "http://localhost:3000")!))
        #expect(HTTPProbe.canProbe(URL(string: "https://127.0.0.1:8443/app")!))
        #expect(HTTPProbe.canProbe(URL(string: "http://[::1]:8080")!))
        #expect(!HTTPProbe.canProbe(URL(string: "http://example.com")!))
        #expect(!HTTPProbe.canProbe(URL(string: "http://192.168.1.2:3000")!))
        #expect(!HTTPProbe.canProbe(URL(string: "postgres://localhost:5432")!))
    }

    @Test("Summaries read naturally")
    func summary() {
        let ok = HTTPProbeResult(
            outcome: .responded(status: 200, title: nil, location: nil), latency: .milliseconds(12))
        #expect(ok.summary == "200 OK")
        #expect(ok.latencyMilliseconds == 12)
        #expect(!ok.isUnhealthy)

        let redirect = HTTPProbeResult(
            outcome: .responded(status: 302, title: nil, location: "/login"), latency: .zero)
        #expect(redirect.summary == "302 Found → /login")
        #expect(
            HTTPProbeResult(outcome: .responded(status: 418, title: nil, location: nil), latency: .zero).summary
                == "418")

        #expect(
            HTTPProbeResult(outcome: .responded(status: 503, title: nil, location: nil), latency: .zero).isUnhealthy)
        #expect(HTTPProbeResult(outcome: .noResponse, latency: .zero).isUnhealthy)
        #expect(!HTTPProbeResult(outcome: .notHTTP, latency: .zero).isUnhealthy)
    }

    @Test("URL errors map to outcomes")
    func errors() {
        #expect(HTTPProbe.outcome(for: URLError(.timedOut)) == .noResponse)
        #expect(HTTPProbe.outcome(for: URLError(.cannotParseResponse)) == .notHTTP)
        #expect(HTTPProbe.outcome(for: URLError(.serverCertificateUntrusted)) == .failed("TLS error"))
    }

    @Test("Probes the address family the socket is bound to, not whatever localhost resolves to")
    func probeURLs() {
        func entry(_ family: ListeningSocket.Family, _ address: ListeningSocket.BoundAddress) -> PortEntry {
            PortEntry(
                socket: ListeningSocket(pid: 1, port: 3000, family: family, address: address),
                process: ProcessDetails(pid: 1, name: "node"))
        }
        let urls = { (e: PortEntry) in HTTPProbe.probeURLs(for: e).map(\.absoluteString) }
        #expect(urls(entry(.ipv4, .loopback)) == ["http://127.0.0.1:3000"])
        #expect(urls(entry(.ipv4, .any)) == ["http://127.0.0.1:3000"])
        #expect(urls(entry(.ipv6, .any)) == ["http://[::1]:3000"])
        #expect(urls(entry(.ipv6, .loopback)) == ["http://[::1]:3000", "http://127.0.0.1:3000"])
        #expect(urls(entry(.ipv4, .specific("10.0.0.5"))).isEmpty)
        #expect(HTTPProbe.probeURLs(for: entry(.ipv6, .loopback)).allSatisfy(HTTPProbe.canProbe))
    }

    @Test("Refuses non-local URLs without making a request")
    func refusesRemote() async {
        let result = await HTTPProbe(timeout: 0.5).probe(URL(string: "http://example.com")!)
        #expect(result.outcome == .failed("Not a local URL"))
    }
}
