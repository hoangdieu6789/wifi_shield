public enum CaptiveState: String, Sendable, Codable {
    case unknown
    case probing
    case online
    case portal

    /// DNS rewrites, HTTP redirects and odd TLS are expected before portal login.
    /// Only after the network is confirmed online do they indicate an attack.
    public var interceptionFindingsAreMeaningful: Bool { self == .online }
}

public enum CaptiveProbeResult: Sendable, Equatable {
    /// The captive-check URL returned the exact expected body.
    case expectedResponse
    /// The request was redirected or the body was replaced.
    case intercepted
    /// Network error / timeout: tells us nothing.
    case failed
}

public enum CaptiveEvent: Sendable, Equatable {
    case joinedNetwork
    case probe(CaptiveProbeResult)
}

public struct CaptivePortalStateMachine: Sendable {
    public private(set) var state: CaptiveState = .unknown

    public init() {}

    public mutating func handle(_ event: CaptiveEvent) {
        switch event {
        case .joinedNetwork:
            state = .probing
        case .probe(.expectedResponse):
            state = .online
        case .probe(.intercepted):
            state = .portal
        case .probe(.failed):
            break
        }
    }
}
