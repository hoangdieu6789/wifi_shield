import Foundation
import Testing
import WSCore
@testable import WSAppCore

@MainActor
@Suite struct NetworkMonitorHistoryTests {
    let twinReading = SensorReading.connected(bssid: "de:ad:be:ef:00:01", router: "10.0.0.1", subnet: "10.0.0.0/24")

    func monitor(_ sensor: FakeSensor, history: InMemoryStore<AlertLog> = InMemoryStore(AlertLog()),
                 mutes: InMemoryStore<MuteList> = InMemoryStore(MuteList()),
                 storage: FakeTrustStorage = FakeTrustStorage(), now: Date = Date()) -> NetworkMonitor {
        NetworkMonitor(sensor: sensor, probes: FakeProbes(), notifier: FakeNotifier(), storage: storage,
                       history: history, mutes: mutes, clock: { now })
    }

    @Test func newAlertIsLoggedOnceAcrossRefreshes() async {
        let sensor = FakeSensor(.connected(ssid: "Cafe", security: .open))
        let history = InMemoryStore(AlertLog())
        let m = monitor(sensor, history: history)
        await m.refresh()
        await m.refresh()
        #expect(m.history.map(\.kind) == [.openNetwork])
        #expect(history.value.entries.count == 1)
    }

    @Test func reappearingAlertIsLoggedAgain() async {
        let sensor = FakeSensor(.connected(ssid: "Cafe", security: .open))
        let m = monitor(sensor)
        await m.refresh()
        sensor.reading = .connected(ssid: "Home", bssid: "11:11:11:11:11:11")
        await m.refresh()
        sensor.reading = .connected(ssid: "Cafe", security: .open)
        await m.refresh()
        #expect(m.history.map(\.kind) == [.openNetwork, .openNetwork])
    }

    @Test func infoAlertsAreNotLogged() async {
        let sensor = FakeSensor(.connected(ssid: "Cafe", security: .open, vpn: .fullTunnel(interface: "utun4")))
        let m = monitor(sensor)
        await m.refresh()
        #expect(m.state.alerts.first?.severity == .info)
        #expect(m.history.isEmpty)
    }

    @Test func historyIsLoadedAndPrunedAtStart() async {
        let now = Date(timeIntervalSinceReferenceDate: 10_000_000)
        var log = AlertLog()
        log.record(Alert(kind: .dnsHijack, severity: .danger, advice: .disconnect, evidence: []), ssid: "Old", at: now - 31 * 86_400)
        log.record(Alert(kind: .openNetwork, severity: .caution, advice: .enableVPN, evidence: []), ssid: "New", at: now - 86_400)
        let m = monitor(FakeSensor(.disconnected), history: InMemoryStore(log), now: now)
        #expect(m.history.map(\.ssid) == ["New"])
    }

    @Test func muteIsSavedAndRestored() async {
        let storage = FakeTrustStorage()
        let mutes = InMemoryStore(MuteList())
        let sensor = FakeSensor(.connected())
        let first = monitor(sensor, mutes: mutes, storage: storage)
        await first.refresh()
        sensor.reading = twinReading
        await first.refresh()
        await first.mute(.evilTwinSuspected)
        #expect(mutes.value.isMuted(.evilTwinSuspected, ssid: "HomeNet"))

        let second = monitor(sensor, mutes: mutes, storage: storage)
        await second.refresh()
        #expect(second.state.alerts.isEmpty)
    }

    @Test func clearHistoryEmptiesAndSaves() async {
        let history = InMemoryStore(AlertLog())
        let m = monitor(FakeSensor(.connected(ssid: "Cafe", security: .open)), history: history)
        await m.refresh()
        m.clearHistory()
        #expect(m.history.isEmpty)
        #expect(history.value.entries.isEmpty)
    }
}
