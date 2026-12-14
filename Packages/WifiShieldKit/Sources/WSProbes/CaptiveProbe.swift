import Foundation
import WSCore

/// Interprets the response of the captive-portal check URL.
public enum CaptiveResponseClassifier {
    /// Exact body Apple serves at captive.apple.com/hotspot-detect.html.
    static let expectedBody = "<HTML><HEAD><TITLE>Success</TITLE></HEAD><BODY>Success</BODY></HTML>"

    /// `status` nil means a transport error (no HTTP response at all).
    public static func classify(status: Int?, body: String?) -> CaptiveProbeResult {
        guard let status else { return .failed }
        switch status {
        case 200:
            let trimmed = body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed == expectedBody ? .expectedResponse : .intercepted
        case 300..<400, 511:
            return .intercepted
        default:
            return .failed
        }
    }
}

/// Performs the captive-portal check: one plain-HTTP GET, redirects not followed, no cache, 5 s timeout.
/// Sends nothing about the user's network. App targets need an ATS exception for captive.apple.com.
public struct CaptiveProbe: Sendable {
    public static let url = URL(string: "http://captive.apple.com/hotspot-detect.html")!

    public init() {}

    public func run() async -> CaptiveProbeResult {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 8
        let session = URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        do {
            let (data, response) = try await session.data(from: Self.url)
            let status = (response as? HTTPURLResponse)?.statusCode
            return CaptiveResponseClassifier.classify(status: status, body: String(decoding: data, as: UTF8.self))
        } catch {
            return .failed
        }
    }
}

private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? {
        nil  // A redirect is itself the signal; never follow it.
    }
}
