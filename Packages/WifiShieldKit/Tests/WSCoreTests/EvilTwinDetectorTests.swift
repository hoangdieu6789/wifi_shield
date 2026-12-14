import Testing
@testable import WSCore

@Suite struct EvilTwinDetectorTests {
    let detector = EvilTwinDetector()

    @Test func unknownNetworkProducesNoFinding() {
        #expect(detector.evaluate(.fixture(), known: nil).isEmpty)
    }

    @Test func knownBSSIDProducesNoFinding() {
        #expect(detector.evaluate(.fixture(), known: .fixture()).isEmpty)
    }

    /// Mesh / enterprise roaming: new BSSID, but same router behind it.
    @Test func newBSSIDWithSameGatewayIsRoaming() {
        let snapshot = NetworkSnapshot.fixture(bssid: "aa:bb:cc:00:00:02")
        #expect(detector.evaluate(snapshot, known: .fixture()).isEmpty)
    }

    @Test func newBSSIDWithOneChangedFieldIsNotEnough() {
        let snapshot = NetworkSnapshot.fixture(bssid: "de:ad:be:ef:00:01", dnsServers: ["10.0.0.53"])
        #expect(detector.evaluate(snapshot, known: .fixture()).isEmpty)
    }

    @Test func newBSSIDWithDifferentGatewayAndSubnetIsSuspected() {
        let snapshot = NetworkSnapshot.fixture(
            bssid: "de:ad:be:ef:00:01", gatewayIP: "10.0.0.1", subnet: "10.0.0.0/24", dnsServers: ["192.168.1.1"]
        )
        let findings = detector.evaluate(snapshot, known: .fixture())
        #expect(findings.map(\.kind) == [.evilTwinSuspected])
        #expect(findings.first?.evidence == [
            .changed(field: .gatewayIP, expected: "192.168.1.1", observed: "10.0.0.1"),
            .changed(field: .subnet, expected: "192.168.1.0/24", observed: "10.0.0.0/24"),
        ])
    }

    /// Attackers often copy the default 192.168.1.1/24 layout; the gateway MAC still differs.
    @Test func gatewayMACMismatchCountsWhenBothSidesKnowIt() {
        let known = NetworkFingerprint.fixture(gatewayMAC: "11:11:11:11:11:11")
        let snapshot = NetworkSnapshot.fixture(
            bssid: "de:ad:be:ef:00:01", gatewayMAC: "22:22:22:22:22:22", dnsServers: ["10.0.0.53"]
        )
        #expect(detector.evaluate(snapshot, known: known).map(\.kind) == [.evilTwinSuspected])
    }

    /// Without root the gateway MAC is unknown (macOS masks ARP entries); it must not count as a mismatch.
    @Test func missingGatewayMACIsNotAMismatch() {
        let known = NetworkFingerprint.fixture(gatewayMAC: "11:11:11:11:11:11")
        let snapshot = NetworkSnapshot.fixture(bssid: "de:ad:be:ef:00:01", gatewayMAC: nil, dnsServers: ["10.0.0.53"])
        #expect(detector.evaluate(snapshot, known: known).isEmpty)
    }

    /// Same router written differently ("0:1b:…" from `arp` vs "00:1B:…") is not a mismatch.
    @Test func gatewayMACFormattingIsNotAMismatch() {
        let known = NetworkFingerprint.fixture(gatewayMAC: "0:1b:2c:3d:4e:5f")
        let snapshot = NetworkSnapshot.fixture(bssid: "de:ad:be:ef:00:01", gatewayMAC: "00:1B:2C:3D:4E:5F", dnsServers: ["10.0.0.53"])
        #expect(detector.evaluate(snapshot, known: known).isEmpty)
    }

    @Test func dnsServerOrderDoesNotMatter() {
        let known = NetworkFingerprint.fixture(dnsServers: ["8.8.8.8", "8.8.4.4"])
        let snapshot = NetworkSnapshot.fixture(bssid: "aa:bb:cc:00:00:02", gatewayIP: "10.0.0.1", dnsServers: ["8.8.4.4", "8.8.8.8"])
        #expect(detector.evaluate(snapshot, known: known).isEmpty)
    }
}
