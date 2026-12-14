/// Detects the gateway's MAC changing while we stay on the same access point (ARP spoofing).
/// Roaming (BSSID change) is left to `EvilTwinDetector`.
public struct GatewayChangeDetector: Sendable {
    public init() {}

    public func evaluate(previous: NetworkSnapshot?, current: NetworkSnapshot) -> [Finding] {
        guard let previous,
              let before = previous.connected, let after = current.connected,
              before.ssid == after.ssid, before.bssid == after.bssid,
              let oldGateway = previous.gateway, let newGateway = current.gateway,
              oldGateway.ip == newGateway.ip,
              let oldMAC = oldGateway.mac.flatMap(MACAddress.normalize),
              let newMAC = newGateway.mac.flatMap(MACAddress.normalize),
              oldMAC != newMAC else { return [] }

        let evidence = [Evidence.changed(field: .gatewayMAC, expected: oldMAC, observed: newMAC)]
        let sharedWithAnotherHost = current.neighbors.contains { ip, mac in
            ip != newGateway.ip && MACAddress.normalize(mac) == newMAC
        }
        return [Finding(kind: sharedWithAnotherHost ? .arpSpoofSuspected : .gatewayMACChanged, evidence: evidence)]
    }
}
