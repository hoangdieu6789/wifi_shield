import Testing
@testable import WSCore

@Suite struct SecurityDowngradeDetectorTests {
    let detector = SecurityDowngradeDetector()
    let home = NetworkFingerprint.fixture(security: .wpa2Personal)

    func snapshot(nearby: [ScannedNetwork], connectedSecurity: WiFiSecurity = .wpa2Personal) -> NetworkSnapshot {
        var snapshot = NetworkSnapshot.fixture(ssid: "Cafe", security: connectedSecurity)
        snapshot.nearby = nearby
        return snapshot
    }

    @Test func openTwinOfKnownWPA2NetworkNearbyIsFlagged() {
        let open = ScannedNetwork(ssid: "HomeNet", bssid: "de:ad:be:ef:00:01", security: .open)
        let findings = detector.evaluate(snapshot(nearby: [open]), known: [home])
        #expect(findings == [Finding(kind: .securityDowngrade, evidence: [
            .securityDowngrade(ssid: "HomeNet", expected: .wpa2Personal, observed: .open, bssid: "de:ad:be:ef:00:01"),
        ])])
    }

    /// WPA2/WPA3 transition mode advertises both; still the same "personal" family.
    @Test(arguments: [WiFiSecurity.wpa3Personal, .wpa2wpa3Transition, .wpaPersonal, .wpa2Personal])
    func samePersonalFamilyIsNotADowngrade(security: WiFiSecurity) {
        let ap = ScannedNetwork(ssid: "HomeNet", bssid: "aa:bb:cc:00:00:09", security: security)
        #expect(detector.evaluate(snapshot(nearby: [ap]), known: [home]).isEmpty)
    }

    @Test func enterpriseNetworkSeenAsPersonalIsFlagged() {
        let office = NetworkFingerprint.fixture(ssid: "Corp", security: .wpa2Enterprise)
        let ap = ScannedNetwork(ssid: "Corp", bssid: "de:ad:be:ef:00:02", security: .wpa2Personal)
        #expect(detector.evaluate(snapshot(nearby: [ap]), known: [office]).map(\.kind) == [.securityDowngrade])
    }

    @Test func unrelatedOpenNetworkIsIgnored() {
        let ap = ScannedNetwork(ssid: "Airport Free WiFi", bssid: "01:02:03:04:05:06", security: .open)
        #expect(detector.evaluate(snapshot(nearby: [ap]), known: [home]).isEmpty)
    }

    /// Without Location permission macOS returns scan results with nil SSID.
    @Test func scanResultsWithoutSSIDAreIgnored() {
        let ap = ScannedNetwork(ssid: nil, bssid: nil, security: .open)
        #expect(detector.evaluate(snapshot(nearby: [ap]), known: [home]).isEmpty)
    }

    @Test func unknownSecurityIsIgnored() {
        let ap = ScannedNetwork(ssid: "HomeNet", bssid: "de:ad:be:ef:00:01", security: .unknown)
        #expect(detector.evaluate(snapshot(nearby: [ap]), known: [home]).isEmpty)
    }

    @Test func connectedToDowngradedCopyOfKnownNetworkIsFlagged() {
        var connected = NetworkSnapshot.fixture(ssid: "HomeNet", bssid: "de:ad:be:ef:00:01", security: .open)
        connected.nearby = []
        #expect(detector.evaluate(connected, known: [home]).map(\.kind) == [.securityDowngrade])
    }

    @Test func sameDowngradedAPSeenTwiceIsReportedOnce() {
        let open = ScannedNetwork(ssid: "HomeNet", bssid: "de:ad:be:ef:00:01", security: .open)
        var snap = NetworkSnapshot.fixture(ssid: "HomeNet", bssid: "de:ad:be:ef:00:01", security: .open)
        snap.nearby = [open, open]
        #expect(detector.evaluate(snap, known: [home]).first?.evidence.count == 1)
    }
}
