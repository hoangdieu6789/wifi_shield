import Testing
@testable import WSCore

@Suite struct GatewayChangeDetectorTests {
    let detector = GatewayChangeDetector()
    let before = NetworkSnapshot.fixture(gatewayMAC: "11:11:11:11:11:11")

    @Test func gatewayMACChangeOnSameAccessPointIsFlagged() {
        let after = NetworkSnapshot.fixture(gatewayMAC: "22:22:22:22:22:22")
        #expect(detector.evaluate(previous: before, current: after) == [Finding(kind: .gatewayMACChanged, evidence: [
            .changed(field: .gatewayMAC, expected: "11:11:11:11:11:11", observed: "22:22:22:22:22:22"),
        ])])
    }

    /// Classic ARP poisoning: the gateway IP now resolves to the MAC of another LAN host.
    @Test func gatewayTakingAnotherHostsMACIsARPSpoofing() {
        var after = NetworkSnapshot.fixture(gatewayMAC: "22:22:22:22:22:22")
        after.neighbors = ["192.168.1.1": "22:22:22:22:22:22", "192.168.1.66": "22:22:22:22:22:22"]
        #expect(detector.evaluate(previous: before, current: after).map(\.kind) == [.arpSpoofSuspected])
    }

    @Test func sameMACProducesNoFinding() {
        #expect(detector.evaluate(previous: before, current: before).isEmpty)
    }

    @Test func roamingToAnotherAccessPointIsNotJudgedHere() {
        let after = NetworkSnapshot.fixture(bssid: "aa:bb:cc:00:00:02", gatewayMAC: "22:22:22:22:22:22")
        #expect(detector.evaluate(previous: before, current: after).isEmpty)
    }

    @Test func differentNetworkIsNotCompared() {
        let after = NetworkSnapshot.fixture(ssid: "Cafe", gatewayMAC: "22:22:22:22:22:22")
        #expect(detector.evaluate(previous: before, current: after).isEmpty)
    }

    @Test func unreadableMACIsNotAChange() {
        let after = NetworkSnapshot.fixture(gatewayMAC: nil)
        #expect(detector.evaluate(previous: before, current: after).isEmpty)
    }

    /// macOS `arp` prints MACs without leading zeros and in lower case; other sources differ.
    @Test func macFormattingDifferencesAreNotAChange() {
        let a = NetworkSnapshot.fixture(gatewayMAC: "0:1b:2c:3d:4e:5f")
        let b = NetworkSnapshot.fixture(gatewayMAC: "00:1B:2C:3D:4E:5F")
        #expect(detector.evaluate(previous: a, current: b).isEmpty)
    }

    @Test func noPreviousSnapshotProducesNoFinding() {
        #expect(detector.evaluate(previous: nil, current: before).isEmpty)
    }
}

@Suite struct MACAddressTests {
    @Test func normalizesPaddingAndCase() {
        #expect(MACAddress.normalize("0:1B:2c:d:4e:5f") == "00:1b:2c:0d:4e:5f")
    }

    @Test func rejectsMalformedValues() {
        #expect(MACAddress.normalize("(incomplete)") == nil)
        #expect(MACAddress.normalize("00:11:22:33:44") == nil)
        #expect(MACAddress.normalize("00:11:22:33:44:zz") == nil)
    }
}
