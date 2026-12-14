/// Locally learned networks and the user's trust decisions. Value type; persisted as JSON by the app.
public struct TrustStore: Sendable, Equatable, Codable {
    public private(set) var fingerprints: [String: NetworkFingerprint] = [:]
    private var trustedSSIDs: Set<String> = []

    public init() {}

    public func fingerprint(for ssid: String) -> NetworkFingerprint? { fingerprints[ssid] }

    public func isTrusted(_ ssid: String) -> Bool { trustedSSIDs.contains(ssid) }

    /// Records what we see. Adds BSSIDs and fills unknown fields, but never replaces known router
    /// fields: a changed router is exactly what `EvilTwinDetector` must keep noticing.
    public mutating func learn(from snapshot: NetworkSnapshot) {
        guard let network = snapshot.connected else { return }
        let observed = Self.fingerprint(of: snapshot, network: network)
        guard var existing = fingerprints[network.ssid] else {
            fingerprints[network.ssid] = observed
            return
        }
        existing.knownBSSIDs.formUnion(observed.knownBSSIDs)
        existing.gatewayIP = existing.gatewayIP ?? observed.gatewayIP
        existing.gatewayMAC = existing.gatewayMAC ?? observed.gatewayMAC
        existing.subnet = existing.subnet ?? observed.subnet
        if existing.dnsServers.isEmpty { existing.dnsServers = observed.dnsServers }
        fingerprints[network.ssid] = existing
    }

    /// User confirmed the router changed: take the current router fields, keep BSSID history and trust.
    public mutating func relearn(from snapshot: NetworkSnapshot) {
        guard let network = snapshot.connected else { return }
        var observed = Self.fingerprint(of: snapshot, network: network)
        if let existing = fingerprints[network.ssid] {
            observed.knownBSSIDs.formUnion(existing.knownBSSIDs)
        }
        fingerprints[network.ssid] = observed
    }

    public mutating func setTrusted(_ trusted: Bool, ssid: String) {
        guard fingerprints[ssid] != nil else { return }
        if trusted { trustedSSIDs.insert(ssid) } else { trustedSSIDs.remove(ssid) }
    }

    public mutating func forget(ssid: String) {
        fingerprints[ssid] = nil
        trustedSSIDs.remove(ssid)
    }

    private static func fingerprint(of snapshot: NetworkSnapshot, network: ConnectedNetwork) -> NetworkFingerprint {
        NetworkFingerprint(
            ssid: network.ssid,
            security: network.security,
            knownBSSIDs: [network.bssid],
            gatewayIP: snapshot.gateway?.ip,
            gatewayMAC: snapshot.gateway?.mac.flatMap(MACAddress.normalize),
            subnet: snapshot.subnet,
            dnsServers: Set(snapshot.dnsServers)
        )
    }
}
