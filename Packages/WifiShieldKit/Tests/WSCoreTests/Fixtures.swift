@testable import WSCore

extension NetworkSnapshot {
    /// Snapshot connected to "HomeNet" unless overridden.
    static func fixture(
        ssid: String = "HomeNet",
        bssid: String = "aa:bb:cc:00:00:01",
        security: WiFiSecurity = .wpa2Personal
    ) -> NetworkSnapshot {
        NetworkSnapshot(connected: ConnectedNetwork(ssid: ssid, bssid: bssid, security: security))
    }
}
