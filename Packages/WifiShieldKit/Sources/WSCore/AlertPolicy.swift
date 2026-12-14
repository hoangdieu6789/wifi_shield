public enum Severity: Int, Sendable, Codable, Comparable {
    /// Nothing to report.
    case safe
    /// Dashboard only.
    case info
    /// Menu bar icon changes, no notification.
    case caution
    /// User notification.
    case danger

    public static func < (lhs: Severity, rhs: Severity) -> Bool { lhs.rawValue < rhs.rawValue }

    /// One level less alarming, never below `.info` (a finding is never silently dropped).
    var lowered: Severity {
        switch self {
        case .danger: .caution
        case .caution, .info: .info
        case .safe: .safe
        }
    }
}

/// The single action we suggest with each alert.
public enum AlertAdvice: String, Sendable, Codable {
    case none
    case enableVPN
    case doNotConnect
    case disconnect
}

public struct AlertContext: Sendable, Equatable {
    public var isTrusted: Bool
    public var vpn: VPNState
    public var connectedBSSID: String?

    public init(isTrusted: Bool, vpn: VPNState, connectedBSSID: String?) {
        self.isTrusted = isTrusted
        self.vpn = vpn
        self.connectedBSSID = connectedBSSID
    }
}

public struct Alert: Sendable, Equatable {
    public var kind: FindingKind
    public var severity: Severity
    public var advice: AlertAdvice
    public var evidence: [Evidence]

    public init(kind: FindingKind, severity: Severity, advice: AlertAdvice, evidence: [Evidence]) {
        self.kind = kind
        self.severity = severity
        self.advice = advice
        self.evidence = evidence
    }
}

/// Turns findings into alerts using context. All severity rules live here, nowhere else.
public struct AlertPolicy: Sendable {
    public init() {}

    public static func overall(_ alerts: [Alert]) -> Severity {
        alerts.map(\.severity).max() ?? .safe
    }

    public func assess(_ findings: [Finding], context: AlertContext) -> [Alert] {
        findings.map { assess($0, context: context) }
    }

    private func assess(_ finding: Finding, context: AlertContext) -> Alert {
        var (severity, advice) = base(finding, context: context)
        let fullTunnel = if case .fullTunnel = context.vpn { true } else { false }

        if context.isTrusted {
            switch finding.kind {
            case .openNetwork, .weakEncryption: severity = .info
            case .dnsHijack: severity = .caution
            default: break
            }
        }
        // A full-tunnel VPN protects traffic, but cannot help a user who joins a fake network.
        if fullTunnel, advice != .doNotConnect {
            severity = severity.lowered
            if advice == .enableVPN { advice = .none }
        }
        return Alert(kind: finding.kind, severity: severity, advice: advice, evidence: finding.evidence)
    }

    private func base(_ finding: Finding, context: AlertContext) -> (Severity, AlertAdvice) {
        switch finding.kind {
        case .openNetwork, .weakEncryption, .gatewayMACChanged:
            return (.caution, .enableVPN)
        case .evilTwinSuspected, .arpSpoofSuspected, .dnsHijack:
            return (.danger, .disconnect)
        case .securityDowngrade:
            let connectedToTwin = finding.evidence.contains {
                if case .securityDowngrade(_, _, _, let bssid) = $0 { return bssid != nil && bssid == context.connectedBSSID }
                return false
            }
            return connectedToTwin ? (.danger, .disconnect) : (.caution, .doNotConnect)
        }
    }
}
