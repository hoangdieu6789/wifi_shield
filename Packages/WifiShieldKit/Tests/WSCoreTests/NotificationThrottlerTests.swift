import Foundation
import Testing
@testable import WSCore

@Suite struct NotificationThrottlerTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    let danger = Alert(kind: .evilTwinSuspected, severity: .danger, advice: .disconnect, evidence: [])

    @Test func firstDangerAlertNotifies() {
        var throttler = NotificationThrottler()
        let notified1 = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0)
        #expect(notified1)
    }

    @Test(arguments: [Severity.caution, .info, .safe])
    func lowerSeveritiesNeverNotify(severity: Severity) {
        var throttler = NotificationThrottler()
        var alert = danger
        alert.severity = severity
        let notified2 = throttler.shouldNotify(alert, ssid: "HomeNet", now: t0)
        #expect(notified2 == false)
    }

    @Test func repeatWithinCooldownIsSuppressed() {
        var throttler = NotificationThrottler(cooldown: 30 * 60)
        _ = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0)
        let notified3 = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0 + 29 * 60)
        #expect(notified3 == false)
    }

    @Test func repeatAfterCooldownNotifiesAgain() {
        var throttler = NotificationThrottler(cooldown: 30 * 60)
        _ = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0)
        let notified4 = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0 + 30 * 60)
        #expect(notified4)
    }

    @Test func suppressedRepeatDoesNotExtendCooldown() {
        var throttler = NotificationThrottler(cooldown: 30 * 60)
        _ = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0)
        _ = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0 + 20 * 60)
        let notified5 = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0 + 31 * 60)
        #expect(notified5)
    }

    @Test func otherKindOrNetworkIsIndependent() {
        var throttler = NotificationThrottler()
        _ = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0)
        var arp = danger
        arp.kind = .arpSpoofSuspected
        let notified6 = throttler.shouldNotify(arp, ssid: "HomeNet", now: t0)
        #expect(notified6)
        let notified7 = throttler.shouldNotify(danger, ssid: "Cafe", now: t0)
        #expect(notified7)
    }

    @Test func mutedKindForNetworkNeverNotifies() {
        var throttler = NotificationThrottler()
        throttler.mute(.evilTwinSuspected, ssid: "HomeNet")
        let notified8 = throttler.shouldNotify(danger, ssid: "HomeNet", now: t0)
        #expect(notified8 == false)
        let notified9 = throttler.shouldNotify(danger, ssid: "Cafe", now: t0)
        #expect(notified9)
    }
}
