import Foundation
import Testing
import WSCore
@testable import WSAppCore

@Suite struct AlertLogTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)
    let twin = Alert(kind: .evilTwinSuspected, severity: .danger, advice: .disconnect,
                     evidence: [.changed(field: .gatewayIP, expected: "192.168.1.1", observed: "10.0.0.1")])

    @Test func recordStoresReadableEntry() {
        var log = AlertLog()
        log.record(twin, ssid: "HomeNet", at: t0)
        let entry = log.entries.first
        #expect(entry?.date == t0)
        #expect(entry?.ssid == "HomeNet")
        #expect(entry?.kind == .evilTwinSuspected)
        #expect(entry?.severity == .danger)
        #expect(entry?.title == "Possible fake Wi-Fi: “HomeNet”")
        #expect(entry?.evidence == ["Router address changed from 192.168.1.1 to 10.0.0.1"])
    }

    @Test func newestEntriesComeFirst() {
        var log = AlertLog()
        log.record(twin, ssid: "A", at: t0)
        log.record(twin, ssid: "B", at: t0 + 60)
        #expect(log.entries.map(\.ssid) == ["B", "A"])
    }

    @Test func entriesOlderThanThirtyDaysArePruned() {
        var log = AlertLog()
        log.record(twin, ssid: "Old", at: t0)
        log.prune(now: t0 + 30 * 86_400 + 1)
        #expect(log.entries.isEmpty)
    }

    @Test func entriesWithinThirtyDaysAreKept() {
        var log = AlertLog()
        log.record(twin, ssid: "Recent", at: t0)
        log.prune(now: t0 + 29 * 86_400)
        #expect(log.entries.count == 1)
    }

    @Test func sizeIsCapped() {
        var log = AlertLog(maxEntries: 3)
        for i in 0..<5 { log.record(twin, ssid: "N\(i)", at: t0 + Double(i)) }
        #expect(log.entries.map(\.ssid) == ["N4", "N3", "N2"])
    }

    @Test func roundTripsThroughJSON() throws {
        var log = AlertLog()
        log.record(twin, ssid: nil, at: t0)
        let decoded = try JSONDecoder().decode(AlertLog.self, from: JSONEncoder().encode(log))
        #expect(decoded == log)
    }
}

@Suite struct MuteListTests {
    @Test func muteIsPerNetworkAndKind() {
        var mutes = MuteList()
        mutes.mute(.openNetwork, ssid: "Cafe")
        #expect(mutes.isMuted(.openNetwork, ssid: "Cafe"))
        #expect(!mutes.isMuted(.openNetwork, ssid: "Home"))
        #expect(!mutes.isMuted(.dnsHijack, ssid: "Cafe"))
    }

    @Test func unmute() {
        var mutes = MuteList()
        mutes.mute(.openNetwork, ssid: "Cafe")
        mutes.unmute(.openNetwork, ssid: "Cafe")
        #expect(!mutes.isMuted(.openNetwork, ssid: "Cafe"))
    }

    @Test func roundTripsThroughJSON() throws {
        var mutes = MuteList()
        mutes.mute(.dnsHijack, ssid: "Hotel")
        #expect(try JSONDecoder().decode(MuteList.self, from: JSONEncoder().encode(mutes)) == mutes)
    }
}
