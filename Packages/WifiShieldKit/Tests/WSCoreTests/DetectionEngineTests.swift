import Testing
@testable import WSCore

@Suite struct DetectionEngineTests {
    func input(
        _ snapshot: NetworkSnapshot,
        previous: NetworkSnapshot? = nil,
        captive: CaptiveState = .online,
        canary: DNSCanaryResult? = nil,
        vpn: VPNState = .inactive
    ) -> DetectionInput {
        DetectionInput(snapshot: snapshot, previous: previous, captive: captive, canary: canary, vpn: vpn)
    }

    @Test func firstVisitToProtectedNetworkIsQuietAndLearns() {
        var engine = DetectionEngine()
        #expect(engine.process(input(.fixture())).isEmpty)
        #expect(engine.trust.fingerprint(for: "HomeNet") != nil)
    }

    @Test func openCafeRaisesCaution() {
        var engine = DetectionEngine()
        let alerts = engine.process(input(.fixture(ssid: "Cafe", security: .open)))
        #expect(alerts.map(\.kind) == [.openNetwork])
        #expect(alerts.first?.severity == .caution)
    }

    @Test func meshRoamingIsQuietAndLearnsBSSID() {
        var engine = DetectionEngine()
        _ = engine.process(input(.fixture()))
        #expect(engine.process(input(.fixture(bssid: "aa:bb:cc:00:00:02"))).isEmpty)
        #expect(engine.trust.fingerprint(for: "HomeNet")?.knownBSSIDs.contains("aa:bb:cc:00:00:02") == true)
    }

    @Test func evilTwinRaisesDangerAndIsNotLearned() {
        var engine = DetectionEngine()
        _ = engine.process(input(.fixture()))
        let twin = NetworkSnapshot.fixture(bssid: "de:ad:be:ef:00:01", gatewayIP: "10.0.0.1", subnet: "10.0.0.0/24")
        let alerts = engine.process(input(twin))
        #expect(alerts.map(\.kind) == [.evilTwinSuspected])
        #expect(alerts.first?.severity == .danger)
        #expect(engine.trust.fingerprint(for: "HomeNet")?.knownBSSIDs.contains("de:ad:be:ef:00:01") == false)
    }

    @Test func trustedOpenNetworkIsInfo() {
        var engine = DetectionEngine()
        _ = engine.process(input(.fixture(ssid: "MyOpenHome", security: .open)))
        engine.trust.setTrusted(true, ssid: "MyOpenHome")
        #expect(engine.process(input(.fixture(ssid: "MyOpenHome", security: .open))).first?.severity == .info)
    }

    @Test func dnsCanaryCountsOnlyWhenOnline() {
        var engine = DetectionEngine()
        #expect(engine.process(input(.fixture(), captive: .portal, canary: .resolved(["10.0.0.1"]))).isEmpty)
        #expect(engine.process(input(.fixture(), captive: .online, canary: .resolved(["10.0.0.1"]))).map(\.kind) == [.dnsHijack])
    }

    @Test func arpSpoofAgainstPreviousSnapshotIsDanger() {
        var engine = DetectionEngine()
        let before = NetworkSnapshot.fixture(gatewayMAC: "11:11:11:11:11:11")
        _ = engine.process(input(before))
        var after = NetworkSnapshot.fixture(gatewayMAC: "22:22:22:22:22:22")
        after.neighbors = ["192.168.1.66": "22:22:22:22:22:22"]
        #expect(engine.process(input(after, previous: before)).map(\.kind) == [.arpSpoofSuspected])
    }

    @Test func downgradedTwinNearbyRaisesCaution() {
        var engine = DetectionEngine()
        _ = engine.process(input(.fixture()))
        var atCafe = NetworkSnapshot.fixture(ssid: "Cafe", bssid: "01:01:01:01:01:01", security: .wpa2Personal)
        atCafe.nearby = [ScannedNetwork(ssid: "HomeNet", bssid: "de:ad:be:ef:00:01", security: .open)]
        let alerts = engine.process(input(atCafe))
        #expect(alerts.map(\.kind) == [.securityDowngrade])
        #expect(alerts.first?.advice == .doNotConnect)
    }

    @Test func alertsAreSortedMostSevereFirst() {
        var engine = DetectionEngine()
        let alerts = engine.process(input(.fixture(ssid: "Cafe", security: .open), canary: .resolved(["10.0.0.1"])))
        #expect(alerts.map(\.severity) == [.danger, .caution])
    }

    @Test func disconnectedProducesNothing() {
        var engine = DetectionEngine()
        #expect(engine.process(input(NetworkSnapshot(connected: nil), canary: .resolved(["10.0.0.1"]))).isEmpty)
    }
}
