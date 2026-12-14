import Foundation
import Testing
import WSCore
@testable import WSAppCore

// MARK: - Fakes

final class FakeSensor: NetworkSensor, @unchecked Sendable {
    var reading: SensorReading
    init(_ reading: SensorReading) { self.reading = reading }
    func read() -> SensorReading { reading }
}

final class FakeProbes: ProbeRunning, @unchecked Sendable {
    var captiveResult: CaptiveProbeResult = .expectedResponse
    var canaryResult: DNSCanaryResult = .nxdomain
    var calls = 0
    func captive() async -> CaptiveProbeResult { calls += 1; return captiveResult }
    func dnsCanary() async -> DNSCanaryResult { calls += 1; return canaryResult }
}

final class FakeNotifier: AlertNotifying, @unchecked Sendable {
    var sent: [AlertCopy] = []
    func notify(_ copy: AlertCopy, alert: Alert) async { sent.append(copy) }
}

final class FakeTrustStorage: TrustPersisting, @unchecked Sendable {
    var stored = TrustStore()
    var saves = 0
    func load() -> TrustStore { stored }
    func save(_ store: TrustStore) throws { stored = store; saves += 1 }
}

// MARK: - Helpers

extension SensorReading {
    static func connected(
        ssid: String? = "HomeNet", bssid: String? = "aa:bb:cc:00:00:01", security: WiFiSecurity = .wpa2Personal,
        router: String = "192.168.1.1", subnet: String = "192.168.1.0/24", vpn: VPNState = .inactive
    ) -> SensorReading {
        let network = ssid.flatMap { s in bssid.map { ConnectedNetwork(ssid: s, bssid: $0, security: security) } }
        let snapshot = NetworkSnapshot(connected: network, gateway: GatewayInfo(ip: router), subnet: subnet, dnsServers: [router])
        return SensorReading(snapshot: snapshot, isAssociated: true, security: security, vpn: vpn)
    }
    static let disconnected = SensorReading(snapshot: NetworkSnapshot(connected: nil), isAssociated: false, security: .unknown, vpn: .inactive)
}

@MainActor
struct Harness {
    let sensor: FakeSensor
    let probes = FakeProbes()
    let notifier = FakeNotifier()
    let storage = FakeTrustStorage()
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let monitor: NetworkMonitor

    init(_ reading: SensorReading = .connected()) {
        sensor = FakeSensor(reading)
        let clockStart = now
        monitor = NetworkMonitor(sensor: sensor, probes: probes, notifier: notifier, storage: storage, clock: { clockStart })
    }
}

// MARK: - Tests

@MainActor
@Suite struct NetworkMonitorTests {
    @Test func notConnectedSkipsProbes() async {
        let h = Harness(.disconnected)
        await h.monitor.refresh()
        #expect(h.monitor.state.phase == .notConnected)
        #expect(h.probes.calls == 0)
    }

    @Test func safeNetworkIsReadyLearnedAndSaved() async {
        let h = Harness()
        await h.monitor.refresh()
        #expect(h.monitor.state.phase == .ready)
        #expect(h.monitor.state.alerts.isEmpty)
        #expect(h.monitor.state.ssid == "HomeNet")
        #expect(h.monitor.state.lastChecked != nil)
        #expect(h.storage.stored.fingerprint(for: "HomeNet") != nil)
        #expect(h.storage.saves == 1)
    }

    @Test func openNetworkCautionDoesNotNotify() async {
        let h = Harness(.connected(ssid: "Cafe", security: .open))
        await h.monitor.refresh()
        #expect(h.monitor.state.alerts.map(\.kind) == [.openNetwork])
        #expect(h.notifier.sent.isEmpty)
    }

    @Test func evilTwinNotifiesOncePerCooldown() async {
        let h = Harness()
        await h.monitor.refresh()
        h.sensor.reading = .connected(bssid: "de:ad:be:ef:00:01", router: "10.0.0.1", subnet: "10.0.0.0/24")
        await h.monitor.refresh()
        await h.monitor.refresh()
        #expect(h.monitor.state.alerts.map(\.kind) == [.evilTwinSuspected])
        #expect(h.notifier.sent.map(\.title) == ["Possible fake Wi-Fi: “HomeNet”"])
    }

    @Test func dnsRedirectionIsIgnoredBehindCaptivePortal() async {
        let h = Harness(.connected(ssid: "Hotel"))
        h.probes.captiveResult = .intercepted
        h.probes.canaryResult = .resolved(["10.1.1.1"])
        await h.monitor.refresh()
        #expect(h.monitor.state.alerts.isEmpty)

        h.probes.captiveResult = .expectedResponse   // user logged in, rewriting continues
        await h.monitor.refresh()
        #expect(h.monitor.state.alerts.map(\.kind) == [.dnsHijack])
    }

    /// Without Location there is no real name; checks still run but nothing is learned.
    @Test func hiddenNameIsEvaluatedButNeverLearned() async {
        let h = Harness(.connected(ssid: nil, bssid: nil, security: .open))
        await h.monitor.refresh()
        #expect(h.monitor.state.ssid == nil)
        #expect(h.monitor.state.alerts.map(\.kind) == [.openNetwork])
        #expect(h.storage.stored.fingerprints.isEmpty)
    }

    @Test func trustingPersistsAndLowersOpenNetworkToInfo() async {
        let h = Harness(.connected(ssid: "MyOpenHome", security: .open))
        await h.monitor.refresh()
        await h.monitor.setTrusted(true)
        #expect(h.monitor.state.isTrusted)
        #expect(h.storage.stored.isTrusted("MyOpenHome"))
        #expect(h.monitor.state.alerts.first?.severity == .info)
    }

    @Test func iChangedMyRouterClearsEvilTwin() async {
        let h = Harness()
        await h.monitor.refresh()
        h.sensor.reading = .connected(bssid: "de:ad:be:ef:00:01", router: "10.0.0.1", subnet: "10.0.0.0/24")
        await h.monitor.refresh()
        await h.monitor.acceptRouterChange()
        #expect(h.monitor.state.alerts.isEmpty)
        #expect(h.storage.stored.fingerprint(for: "HomeNet")?.gatewayIP == "10.0.0.1")
    }

    @Test func mutedAlertIsHiddenAndNotNotified() async {
        let h = Harness()
        await h.monitor.refresh()
        h.sensor.reading = .connected(bssid: "de:ad:be:ef:00:01", router: "10.0.0.1", subnet: "10.0.0.0/24")
        await h.monitor.mute(.evilTwinSuspected)
        await h.monitor.refresh()
        #expect(h.monitor.state.alerts.isEmpty)
        #expect(h.notifier.sent.isEmpty)
    }

    @Test func disabledProbesMakeNoNetworkRequests() async {
        let h = Harness()
        h.monitor.probesEnabled = false
        await h.monitor.refresh()
        #expect(h.probes.calls == 0)
        #expect(h.monitor.state.phase == .ready)
    }

    @Test func storedTrustIsLoadedAtStart() async {
        var stored = TrustStore()
        stored.learn(from: SensorReading.connected().snapshot)
        stored.setTrusted(true, ssid: "HomeNet")
        let h = Harness()
        h.storage.stored = stored
        let monitor = NetworkMonitor(sensor: h.sensor, probes: h.probes, notifier: h.notifier, storage: h.storage, clock: { Date() })
        await monitor.refresh()
        #expect(monitor.state.isTrusted)
    }
}
