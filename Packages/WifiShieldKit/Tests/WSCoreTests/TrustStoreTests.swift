import Foundation
import Testing
@testable import WSCore

@Suite struct TrustStoreTests {
    @Test func firstVisitLearnsFingerprintButDoesNotTrust() {
        var store = TrustStore()
        store.learn(from: .fixture())
        #expect(store.fingerprint(for: "HomeNet") == .fixture())
        #expect(store.isTrusted("HomeNet") == false)
    }

    @Test func roamingAddsNewBSSID() {
        var store = TrustStore()
        store.learn(from: .fixture())
        store.learn(from: .fixture(bssid: "aa:bb:cc:00:00:02"))
        #expect(store.fingerprint(for: "HomeNet")?.knownBSSIDs == ["aa:bb:cc:00:00:01", "aa:bb:cc:00:00:02"])
    }

    /// Learning must never absorb an attacker's router into a known fingerprint.
    @Test func learningNeverOverwritesKnownRouterFields() {
        var store = TrustStore()
        store.learn(from: .fixture())
        store.learn(from: .fixture(gatewayIP: "10.0.0.1", subnet: "10.0.0.0/24", dnsServers: ["10.0.0.53"]))
        let fingerprint = store.fingerprint(for: "HomeNet")
        #expect(fingerprint?.gatewayIP == "192.168.1.1")
        #expect(fingerprint?.subnet == "192.168.1.0/24")
        #expect(fingerprint?.dnsServers == ["192.168.1.1"])
    }

    /// e.g. the privileged helper gets installed later and the gateway MAC becomes readable.
    @Test func learningFillsFieldsThatWereUnknown() {
        var store = TrustStore()
        store.learn(from: .fixture(gatewayMAC: nil))
        store.learn(from: .fixture(gatewayMAC: "0:1b:2c:3d:4e:5f"))
        #expect(store.fingerprint(for: "HomeNet")?.gatewayMAC == "00:1b:2c:3d:4e:5f")
    }

    @Test func disconnectedSnapshotLearnsNothing() {
        var store = TrustStore()
        store.learn(from: NetworkSnapshot(connected: nil))
        #expect(store.fingerprints.isEmpty)
    }

    @Test func userCanTrustAndUntrust() {
        var store = TrustStore()
        store.learn(from: .fixture())
        store.setTrusted(true, ssid: "HomeNet")
        #expect(store.isTrusted("HomeNet"))
        store.setTrusted(false, ssid: "HomeNet")
        #expect(store.isTrusted("HomeNet") == false)
    }

    @Test func trustingUnknownNetworkDoesNothing() {
        var store = TrustStore()
        store.setTrusted(true, ssid: "Nowhere")
        #expect(store.isTrusted("Nowhere") == false)
    }

    /// User confirmed "my router changed": replace router fields, keep known BSSIDs and trust.
    @Test func relearnReplacesRouterFields() {
        var store = TrustStore()
        store.learn(from: .fixture())
        store.setTrusted(true, ssid: "HomeNet")
        store.relearn(from: .fixture(bssid: "aa:bb:cc:00:00:09", gatewayIP: "10.0.0.1", subnet: "10.0.0.0/24", dnsServers: ["10.0.0.53"]))
        let fingerprint = store.fingerprint(for: "HomeNet")
        #expect(fingerprint?.gatewayIP == "10.0.0.1")
        #expect(fingerprint?.subnet == "10.0.0.0/24")
        #expect(fingerprint?.dnsServers == ["10.0.0.53"])
        #expect(fingerprint?.knownBSSIDs == ["aa:bb:cc:00:00:01", "aa:bb:cc:00:00:09"])
        #expect(store.isTrusted("HomeNet"))
    }

    @Test func forgetRemovesNetwork() {
        var store = TrustStore()
        store.learn(from: .fixture())
        store.forget(ssid: "HomeNet")
        #expect(store.fingerprint(for: "HomeNet") == nil)
    }

    @Test func roundTripsThroughJSON() throws {
        var store = TrustStore()
        store.learn(from: .fixture())
        store.setTrusted(true, ssid: "HomeNet")
        let data = try JSONEncoder().encode(store)
        let decoded = try JSONDecoder().decode(TrustStore.self, from: data)
        #expect(decoded == store)
    }
}
