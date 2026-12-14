import Testing
import WSCore
@testable import WSAppCore

@Suite struct EvidenceTextTests {
    @Test func routerAddressChange() {
        #expect(EvidenceText.describe(.changed(field: .gatewayIP, expected: "192.168.1.1", observed: "10.0.0.1"))
                == "Router address changed from 192.168.1.1 to 10.0.0.1")
    }

    @Test func otherFieldChanges() {
        #expect(EvidenceText.describe(.changed(field: .subnet, expected: "a", observed: "b")) == "Network range changed from a to b")
        #expect(EvidenceText.describe(.changed(field: .dnsServers, expected: "a", observed: "b")) == "DNS servers changed from a to b")
        #expect(EvidenceText.describe(.changed(field: .gatewayMAC, expected: "a", observed: "b")) == "Router hardware address changed from a to b")
    }

    @Test func securityDowngrade() {
        let text = EvidenceText.describe(.securityDowngrade(ssid: "HomeNet", expected: .wpa2Personal, observed: .open, bssid: "de:ad:be:ef:00:01"))
        #expect(text == "“HomeNet” uses WPA2 Personal, but access point de:ad:be:ef:00:01 offers Open")
    }

    @Test func securityDowngradeWithoutBSSID() {
        let text = EvidenceText.describe(.securityDowngrade(ssid: "HomeNet", expected: .wpa2Personal, observed: .open, bssid: nil))
        #expect(text == "“HomeNet” uses WPA2 Personal, but a copy offers Open")
    }

    @Test func dnsCanary() {
        #expect(EvidenceText.describe(.dnsCanaryResolved(addresses: ["203.0.113.7", "203.0.113.8"]))
                == "A made-up web address was answered with 203.0.113.7, 203.0.113.8")
    }
}

@MainActor
@Suite struct NetworkMonitorNetworksTests {
    @Test func knownNetworksAreSortedWithTrust() async {
        let h = Harness(.connected(ssid: "Zeta"))
        await h.monitor.refresh()
        h.sensor.reading = .connected(ssid: "Alpha", bssid: "aa:aa:aa:aa:aa:aa")
        await h.monitor.refresh()
        await h.monitor.setTrusted(true)
        #expect(h.monitor.knownNetworks.map(\.ssid) == ["Alpha", "Zeta"])
        #expect(h.monitor.knownNetworks.map(\.isTrusted) == [true, false])
        #expect(h.monitor.knownNetworks.first?.accessPointCount == 1)
    }

    @Test func forgetRemovesAndPersists() async {
        let h = Harness()
        await h.monitor.refresh()
        await h.monitor.forget(ssid: "HomeNet")
        #expect(h.monitor.knownNetworks.isEmpty)
        #expect(h.storage.stored.fingerprint(for: "HomeNet") == nil)
    }

    @Test func trustAnyKnownNetworkByName() async {
        let h = Harness()
        await h.monitor.refresh()
        h.sensor.reading = .connected(ssid: "Office", bssid: "bb:bb:bb:bb:bb:bb")
        await h.monitor.refresh()
        await h.monitor.setTrusted(true, ssid: "HomeNet")
        #expect(h.storage.stored.isTrusted("HomeNet"))
        #expect(h.monitor.state.isTrusted == false)   // current network (Office) unchanged
    }
}
