/// Detects a known SSID advertised (or joined) with weaker security than we learned,
/// the classic Evil Twin trick: copy the name, drop the password.
public struct SecurityDowngradeDetector: Sendable {
    public init() {}

    public func evaluate(_ snapshot: NetworkSnapshot, known: [NetworkFingerprint]) -> [Finding] {
        let knownBySSID = Dictionary(known.map { ($0.ssid, $0) }, uniquingKeysWith: { first, _ in first })

        var candidates = snapshot.nearby
        if let connected = snapshot.connected {
            candidates.insert(ScannedNetwork(ssid: connected.ssid, bssid: connected.bssid, security: connected.security), at: 0)
        }

        var evidence: [Evidence] = []
        for ap in candidates {
            guard let ssid = ap.ssid, let fingerprint = knownBySSID[ssid],
                  let observedRank = ap.security.strengthRank,
                  let expectedRank = fingerprint.security.strengthRank,
                  observedRank < expectedRank else { continue }
            let item = Evidence.securityDowngrade(ssid: ssid, expected: fingerprint.security, observed: ap.security, bssid: ap.bssid)
            if !evidence.contains(item) { evidence.append(item) }
        }
        return evidence.isEmpty ? [] : [Finding(kind: .securityDowngrade, evidence: evidence)]
    }
}

extension WiFiSecurity {
    /// Security family strength. Modes in the same family (e.g. WPA2 vs WPA3 transition) compare equal.
    /// Nil for `.unknown`, which never counts as a downgrade.
    var strengthRank: Int? {
        switch self {
        case .open: 0
        case .wep: 1
        case .wpaPersonal, .wpa2Personal, .wpa3Personal, .wpa2wpa3Transition: 2
        case .wpaEnterprise, .wpa2Enterprise, .wpa3Enterprise: 3
        case .unknown: nil
        }
    }
}
