/// Result of resolving a hostname that cannot exist.
public enum DNSCanaryResult: Sendable, Equatable {
    case nxdomain
    case resolved([String])
    case failed
}

public enum DNSCanary {
    private static let labelAlphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
    private static let tldAlphabet = Array("abcdefghijklmnopqrstuvwxyz")

    /// A random two-label name with a random TLD, e.g. "k3j9x0q2mz7a.qzvxwtrp".
    /// The resolver must forward it (unlike reserved ".invalid"), and only root servers see it.
    public static func makeHostname() -> String {
        let label = String((0..<Int.random(in: 10...20)).map { _ in labelAlphabet.randomElement()! })
        let tld = String((0..<Int.random(in: 8...12)).map { _ in tldAlphabet.randomElement()! })
        return "\(label).\(tld)"
    }
}

/// A canary answer means the network's DNS rewrites non-existent names (hijack or NXDOMAIN ad redirect).
/// Captive portals do this on purpose before login, so it only counts once the network is online.
public struct DNSHijackDetector: Sendable {
    public init() {}

    public func evaluate(canary: DNSCanaryResult, captive: CaptiveState) -> [Finding] {
        guard captive.interceptionFindingsAreMeaningful,
              case .resolved(let addresses) = canary, !addresses.isEmpty else { return [] }
        return [Finding(kind: .dnsHijack, evidence: [.dnsCanaryResolved(addresses: addresses)])]
    }
}
