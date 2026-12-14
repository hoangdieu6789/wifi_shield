/// Everything one detection pass needs. Built by the platform layer from sensors and probes.
public struct DetectionInput: Sendable {
    public var snapshot: NetworkSnapshot
    /// Previous snapshot in the same session, for change-based detectors.
    public var previous: NetworkSnapshot?
    public var captive: CaptiveState
    /// Nil when the canary probe has not run (or probes are disabled).
    public var canary: DNSCanaryResult?
    public var vpn: VPNState

    public init(snapshot: NetworkSnapshot, previous: NetworkSnapshot?, captive: CaptiveState, canary: DNSCanaryResult?, vpn: VPNState) {
        self.snapshot = snapshot
        self.previous = previous
        self.captive = captive
        self.canary = canary
        self.vpn = vpn
    }
}

/// Runs all detectors, applies the alert policy, then learns the network if it looks safe.
public struct DetectionEngine: Sendable {
    public var trust: TrustStore
    public var policy = AlertPolicy()

    public init(trust: TrustStore = TrustStore()) {
        self.trust = trust
    }

    public mutating func process(_ input: DetectionInput) -> [Alert] {
        let snapshot = input.snapshot
        guard let network = snapshot.connected else { return [] }

        // Detect against what we knew *before* this snapshot.
        let known = trust.fingerprint(for: network.ssid)
        var findings = OpenNetworkDetector().evaluate(snapshot)
        findings += SecurityDowngradeDetector().evaluate(snapshot, known: Array(trust.fingerprints.values))
        findings += EvilTwinDetector().evaluate(snapshot, known: known)
        findings += GatewayChangeDetector().evaluate(previous: input.previous, current: snapshot)
        if let canary = input.canary {
            findings += DNSHijackDetector().evaluate(canary: canary, captive: input.captive)
        }

        let context = AlertContext(isTrusted: trust.isTrusted(network.ssid), vpn: input.vpn, connectedBSSID: network.bssid)
        let alerts = policy.assess(findings, context: context).sorted { $0.severity > $1.severity }

        // Never learn from a network that currently looks hostile.
        if AlertPolicy.overall(alerts) < .danger {
            trust.learn(from: snapshot)
        }
        return alerts
    }
}
