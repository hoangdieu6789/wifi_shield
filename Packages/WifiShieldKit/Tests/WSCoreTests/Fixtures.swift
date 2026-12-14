@testable import WSCore

extension NetworkSnapshot {
    /// Snapshot connected to "HomeNet" behind 192.168.1.1/24 unless overridden.
    static func fixture(
        ssid: String = "HomeNet",
        bssid: String = "aa:bb:cc:00:00:01",
        security: WiFiSecurity = .wpa2Personal,
        gatewayIP: String? = "192.168.1.1",
        gatewayMAC: String? = nil,
        subnet: String? = "192.168.1.0/24",
        dnsServers: [String] = ["192.168.1.1"]
    ) -> NetworkSnapshot {
        NetworkSnapshot(
            connected: ConnectedNetwork(ssid: ssid, bssid: bssid, security: security),
            gateway: gatewayIP.map { GatewayInfo(ip: $0, mac: gatewayMAC) },
            subnet: subnet,
            dnsServers: dnsServers
        )
    }
}

extension NetworkFingerprint {
    /// Learned fingerprint of "HomeNet" matching `NetworkSnapshot.fixture()` defaults.
    static func fixture(
        ssid: String = "HomeNet",
        security: WiFiSecurity = .wpa2Personal,
        knownBSSIDs: Set<String> = ["aa:bb:cc:00:00:01"],
        gatewayIP: String? = "192.168.1.1",
        gatewayMAC: String? = nil,
        subnet: String? = "192.168.1.0/24",
        dnsServers: Set<String> = ["192.168.1.1"]
    ) -> NetworkFingerprint {
        NetworkFingerprint(
            ssid: ssid, security: security, knownBSSIDs: knownBSSIDs,
            gatewayIP: gatewayIP, gatewayMAC: gatewayMAC, subnet: subnet, dnsServers: dnsServers
        )
    }
}
