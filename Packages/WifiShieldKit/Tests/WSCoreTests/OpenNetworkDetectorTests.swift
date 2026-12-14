import Testing
@testable import WSCore

@Suite struct OpenNetworkDetectorTests {
    let detector = OpenNetworkDetector()

    @Test func openNetworkProducesOpenNetworkFinding() {
        let snapshot = NetworkSnapshot.fixture(security: .open)
        let findings = detector.evaluate(snapshot)
        #expect(findings.map(\.kind) == [.openNetwork])
    }

    @Test func wepNetworkProducesWeakEncryptionFinding() {
        let snapshot = NetworkSnapshot.fixture(security: .wep)
        #expect(detector.evaluate(snapshot).map(\.kind) == [.weakEncryption])
    }

    @Test(arguments: [WiFiSecurity.wpa2Personal, .wpa3Personal, .wpa2Enterprise, .wpa3Enterprise, .wpa2wpa3Transition])
    func protectedNetworkProducesNoFinding(security: WiFiSecurity) {
        #expect(detector.evaluate(.fixture(security: security)).isEmpty)
    }

    @Test func notConnectedProducesNoFinding() {
        #expect(detector.evaluate(NetworkSnapshot(connected: nil)).isEmpty)
    }
}
