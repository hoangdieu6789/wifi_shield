/// Detects a known SSID served by a different router (Evil Twin).
///
/// Mesh/enterprise roaming changes the BSSID but keeps the router, so a new BSSID alone is never
/// suspicious. We alert only when at least `minimumMismatches` router-side fields differ.
public struct EvilTwinDetector: Sendable {
    public var minimumMismatches: Int

    public init(minimumMismatches: Int = 2) {
        self.minimumMismatches = minimumMismatches
    }

    public func evaluate(_ snapshot: NetworkSnapshot, known: NetworkFingerprint?) -> [Finding] {
        guard let network = snapshot.connected, let known, known.ssid == network.ssid else { return [] }
        guard !known.knownBSSIDs.contains(network.bssid) else { return [] }

        var evidence: [Evidence] = []
        func compare(_ field: FingerprintField, _ expected: String?, _ observed: String?) {
            guard let expected, let observed, expected != observed else { return }
            evidence.append(.changed(field: field, expected: expected, observed: observed))
        }
        compare(.gatewayIP, known.gatewayIP, snapshot.gateway?.ip)
        compare(.gatewayMAC, known.gatewayMAC.flatMap(MACAddress.normalize), snapshot.gateway?.mac.flatMap(MACAddress.normalize))
        compare(.subnet, known.subnet, snapshot.subnet)
        if !known.dnsServers.isEmpty, !snapshot.dnsServers.isEmpty, known.dnsServers != Set(snapshot.dnsServers) {
            evidence.append(.changed(
                field: .dnsServers,
                expected: known.dnsServers.sorted().joined(separator: ", "),
                observed: snapshot.dnsServers.sorted().joined(separator: ", ")
            ))
        }

        guard evidence.count >= minimumMismatches else { return [] }
        return [Finding(kind: .evilTwinSuspected, evidence: evidence)]
    }
}
