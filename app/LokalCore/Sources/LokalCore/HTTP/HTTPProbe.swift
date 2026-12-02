import Foundation

/// What a single request to a local web server found.
public struct HTTPProbeResult: Sendable, Hashable {
    public enum Outcome: Sendable, Hashable {
        /// The server answered. `location` is set for redirects, which are reported rather than followed.
        case responded(status: Int, title: String?, location: String?)
        /// Something accepted the connection but did not speak HTTP.
        case notHTTP
        /// The connection was refused or the request timed out.
        case noResponse
        /// Any other failure, with a short reason.
        case failed(String)
    }

    public let outcome: Outcome
    /// Time from sending the request to the response headers.
    public let latency: Duration

    public init(outcome: Outcome, latency: Duration) {
        self.outcome = outcome
        self.latency = latency
    }

    public var status: Int? {
        if case .responded(let status, _, _) = outcome { return status }
        return nil
    }

    public var title: String? {
        if case .responded(_, let title, _) = outcome { return title }
        return nil
    }

    /// A server error or a server that stopped answering: worth flagging on the row.
    public var isUnhealthy: Bool {
        switch outcome {
        case .responded(let status, _, _): status >= 500
        case .noResponse: true
        case .notHTTP, .failed: false
        }
    }

    /// "200 OK", "302 Found → /login", "No response".
    public var summary: String {
        switch outcome {
        case .responded(let status, _, let location):
            let base = Self.reasonPhrases[status].map { "\(status) \($0)" } ?? "\(status)"
            return location.map { "\(base) → \($0)" } ?? base
        case .notHTTP: return "Not an HTTP server"
        case .noResponse: return "No response"
        case .failed(let reason): return reason
        }
    }

    /// Standard phrases for the codes dev servers commonly return. Foundation's own table says "no error" for 200.
    static let reasonPhrases: [Int: String] = [
        200: "OK", 201: "Created", 204: "No Content", 301: "Moved Permanently", 302: "Found", 303: "See Other",
        304: "Not Modified", 307: "Temporary Redirect", 308: "Permanent Redirect", 400: "Bad Request",
        401: "Unauthorized", 403: "Forbidden", 404: "Not Found", 405: "Method Not Allowed", 426: "Upgrade Required",
        500: "Internal Server Error", 501: "Not Implemented", 502: "Bad Gateway", 503: "Service Unavailable",
        504: "Gateway Timeout",
    ]

    public var latencyMilliseconds: Int {
        let (seconds, attoseconds) = latency.components
        return Int(seconds) * 1000 + Int(attoseconds / 1_000_000_000_000_000)
    }
}

/// Sends one GET to a server on this machine and reports status, page title and latency.
///
/// Only loopback hosts are ever contacted: non-local URLs are rejected up front and redirects are reported,
/// never followed. No cookies, cache or proxies. Self-signed certificates are accepted for loopback hosts,
/// since that is what local HTTPS dev servers use.
public final class HTTPProbe: NSObject, Sendable, URLSessionTaskDelegate {
    public static let loopbackHosts: Set<String> = ["localhost", "127.0.0.1", "::1", "[::1]"]
    static let bodyLimit = 64 * 1024

    private let session: URLSession
    private let timeout: TimeInterval

    public init(timeout: TimeInterval = 2) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout * 2
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.connectionProxyDictionary = [:]
        configuration.waitsForConnectivity = false
        configuration.httpAdditionalHeaders = ["User-Agent": "Lokal"]
        session = URLSession(configuration: configuration)
        self.timeout = timeout
    }

    /// Where to send the probe for an entry: its URL, pointed at the exact loopback address its socket is bound
    /// to. `localhost` alone is not enough: it may resolve to `::1` while this server listens on `127.0.0.1`,
    /// and a different server sharing the port on the other address family would answer instead.
    /// Ordered by preference. Empty for servers bound to a specific non-loopback address, which are not probed.
    public static func probeURLs(for entry: PortEntry) -> [URL] {
        guard entry.opensInBrowser, canProbe(entry.url),
            let components = URLComponents(url: entry.url, resolvingAgainstBaseURL: false)
        else { return [] }
        let hosts: [String]
        switch (entry.socket.family, entry.socket.address) {
        case (.ipv4, .loopback), (.ipv4, .any): hosts = ["127.0.0.1"]
        case (.ipv6, .any): hosts = ["[::1]"]
        // An IPv6 socket can also be bound to the IPv4-mapped loopback, which only IPv4 reaches.
        case (.ipv6, .loopback): hosts = ["[::1]", "127.0.0.1"]
        case (_, .specific): hosts = []
        }
        return hosts.compactMap { host in
            var copy = components
            copy.host = host
            return copy.url
        }
    }

    /// Probes the entry's own socket, falling back to the next address only when nothing answered.
    public func probe(_ entry: PortEntry) async -> HTTPProbeResult? {
        var last: HTTPProbeResult?
        for url in Self.probeURLs(for: entry) {
            let result = await probe(url)
            if result.outcome != .noResponse { return result }
            last = result
        }
        return last
    }

    public static func canProbe(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
            let host = url.host()?.lowercased()
        else { return false }
        return loopbackHosts.contains(host)
    }

    public func probe(_ url: URL) async -> HTTPProbeResult {
        let clock = ContinuousClock()
        let start = clock.now
        guard Self.canProbe(url) else {
            return HTTPProbeResult(outcome: .failed("Not a local URL"), latency: .zero)
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.setValue("text/html,*/*;q=0.8", forHTTPHeaderField: "Accept")

        do {
            let (bytes, response) = try await session.bytes(for: request, delegate: self)
            let latency = clock.now - start
            guard let http = response as? HTTPURLResponse else {
                bytes.task.cancel()
                return HTTPProbeResult(outcome: .notHTTP, latency: latency)
            }
            let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            var title: String?
            if contentType.isEmpty || contentType.contains("html") {
                var body = Data()
                body.reserveCapacity(8 * 1024)
                for try await byte in bytes {
                    body.append(byte)
                    if body.count >= Self.bodyLimit { break }
                }
                title = HTMLTitle.extract(from: body)
            }
            bytes.task.cancel()
            let location = (300..<400).contains(http.statusCode) ? http.value(forHTTPHeaderField: "Location") : nil
            return HTTPProbeResult(
                outcome: .responded(status: http.statusCode, title: title, location: location), latency: latency)
        } catch {
            return HTTPProbeResult(outcome: Self.outcome(for: error), latency: clock.now - start)
        }
    }

    static func outcome(for error: any Error) -> HTTPProbeResult.Outcome {
        guard let urlError = error as? URLError else { return .failed("Request failed") }
        switch urlError.code {
        case .timedOut, .cannotConnectToHost, .networkConnectionLost, .cannotFindHost:
            return .noResponse
        case .badServerResponse, .cannotParseResponse, .zeroByteResource:
            return .notHTTP
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
            .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot, .clientCertificateRejected:
            return .failed("TLS error")
        default:
            return .failed("Request failed")
        }
    }

    // MARK: URLSessionTaskDelegate

    public func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }

    public func urlSession(
        _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
            Self.loopbackHosts.contains(space.host.lowercased()), let trust = space.serverTrust
        else { return (.performDefaultHandling, nil) }
        return (.useCredential, URLCredential(trust: trust))
    }
}

/// Pulls the document title out of the start of an HTML page.
public enum HTMLTitle {
    static let maximumLength = 120

    public static func extract(from data: Data) -> String? {
        extract(from: String(decoding: data, as: UTF8.self))
    }

    public static func extract(from html: String) -> String? {
        // Only look in the head, so an inline SVG's <title> in the body is not mistaken for the page's.
        let head = html.range(of: "</head", options: .caseInsensitive).map { html[..<$0.lowerBound] } ?? html[...]
        guard let open = head.range(of: "<title", options: .caseInsensitive),
            let openEnd = head[open.upperBound...].firstIndex(of: ">"),
            let close = head[openEnd...].range(of: "</title", options: .caseInsensitive)
        else { return nil }
        let raw = head[head.index(after: openEnd)..<close.lowerBound]
        let collapsed = decodeEntities(String(raw))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        return collapsed.count > maximumLength ? String(collapsed.prefix(maximumLength - 1)) + "…" : collapsed
    }

    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "mdash": "—", "ndash": "–",
        "middot": "·", "hellip": "…", "copy": "©", "reg": "®", "trade": "™", "bull": "•", "rsquo": "’",
        "lsquo": "‘", "rdquo": "”", "ldquo": "“",
    ]

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            guard character == "&", let semicolon = text[index...].prefix(12).firstIndex(of: ";") else {
                result.append(character)
                index = text.index(after: index)
                continue
            }
            let name = text[text.index(after: index)..<semicolon]
            if let decoded = decode(entity: name) {
                result += decoded
                index = text.index(after: semicolon)
            } else {
                result.append(character)
                index = text.index(after: index)
            }
        }
        return result
    }

    private static func decode(entity name: Substring) -> String? {
        if name.hasPrefix("#x") || name.hasPrefix("#X") {
            return UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
        }
        if name.hasPrefix("#") {
            return UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
        }
        return named[String(name)]
    }
}
