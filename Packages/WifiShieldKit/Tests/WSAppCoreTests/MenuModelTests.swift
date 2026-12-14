import Foundation
import Testing
import WSCore
@testable import WSAppCore

@Suite struct MenuModelTests {
    let now = Date(timeIntervalSinceReferenceDate: 10_000)

    func state(
        phase: MonitorPhase = .ready,
        ssid: String? = "HomeNet",
        alerts: [Alert] = [],
        trusted: Bool = false,
        vpn: VPNState = .inactive,
        lastChecked: Date? = nil
    ) -> MonitorState {
        MonitorState(phase: phase, ssid: ssid, security: .wpa2Personal, routerIP: "192.168.1.1", vpn: vpn,
                     alerts: alerts, isTrusted: trusted, lastChecked: lastChecked ?? now)
    }
    let danger = Alert(kind: .evilTwinSuspected, severity: .danger, advice: .disconnect, evidence: [])
    let caution = Alert(kind: .openNetwork, severity: .caution, advice: .enableVPN, evidence: [])

    @Test func safeNetwork() {
        let menu = MenuModel.make(state(), now: now)
        #expect(menu.status == .safe)
        #expect(menu.header.title == "This Network Looks Safe")
        #expect(menu.header.subtitle == "Checked just now")
        #expect(menu.menuBarSymbol == "checkmark.shield")
        #expect(menu.infoLines == ["HomeNet · WPA2 Personal", "Router 192.168.1.1 · VPN Off"])
        #expect(menu.alertItems.isEmpty)
        #expect(menu.trust == MenuModel.Trust(isOn: false, isEnabled: true))
        #expect(menu.accessibilityLabel == "WifiShield, safe")
    }

    @Test func dangerAlertDisablesTrustAndShowsRouterActions() {
        let menu = MenuModel.make(state(alerts: [danger], trusted: true), now: now)
        #expect(menu.status == .danger)
        #expect(menu.menuBarSymbol == "xmark.shield.fill")
        #expect(menu.trust == MenuModel.Trust(isOn: true, isEnabled: false))
        #expect(menu.alertItems.first?.title == "Possible Fake Wi-Fi — Disconnect Now")
        #expect(menu.alertItems.first?.actions == [.openWiFiSettings, .iChangedMyRouter, .showDetails, .muteOnThisNetwork])
    }

    @Test func cautionAlertOffersVPNSettings() {
        let menu = MenuModel.make(state(alerts: [caution]), now: now)
        #expect(menu.status == .caution)
        #expect(menu.alertItems.first?.actions == [.openVPNSettings, .showDetails, .muteOnThisNetwork])
    }

    /// Without Location there is no SSID: show Limited instead of a misleading Safe.
    @Test func missingNameIsLimitedWithFixAction() {
        let menu = MenuModel.make(state(phase: .ready, ssid: nil), now: now)
        #expect(menu.status == .limited)
        #expect(menu.header.title == "Some Checks Are Off")
        #expect(menu.infoLines.first == "Name Hidden · WPA2 Personal")
        #expect(menu.extraAction == .allowLocationAccess)
        #expect(menu.trust.isEnabled == false)
    }

    /// A real warning is more important than "some checks are off".
    @Test func cautionBeatsLimited() {
        #expect(MenuModel.make(state(ssid: nil, alerts: [caution]), now: now).status == .caution)
    }

    @Test func notConnected() {
        let menu = MenuModel.make(state(phase: .notConnected), now: now)
        #expect(menu.status == .off)
        #expect(menu.infoLines.isEmpty)
        #expect(menu.extraAction == .openWiFiSettings)
        #expect(menu.checkNowEnabled == false)
    }

    @Test func checking() {
        let menu = MenuModel.make(state(phase: .checking), now: now)
        #expect(menu.status == .checking)
        #expect(menu.header.subtitle == "Testing login page and DNS")
        #expect(menu.checkNowEnabled == false)
    }

    @Test func relativeCheckTime() {
        #expect(MenuModel.make(state(lastChecked: now - 30), now: now).header.subtitle == "Checked just now")
        #expect(MenuModel.make(state(lastChecked: now - 60), now: now).header.subtitle == "Checked 1 min ago")
        #expect(MenuModel.make(state(lastChecked: now - 125 * 60), now: now).header.subtitle == "Checked 2 hr ago")
    }

    @Test func vpnLine() {
        #expect(MenuModel.make(state(vpn: .fullTunnel(interface: "utun4")), now: now).infoLines.last == "Router 192.168.1.1 · VPN On")
        #expect(MenuModel.make(state(vpn: .splitTunnel(interface: "utun4")), now: now).infoLines.last == "Router 192.168.1.1 · VPN On (Some Traffic)")
    }

    @Test func atMostThreeAlertsWithOverflowNote() {
        let alerts = Array(repeating: caution, count: 5)
        let menu = MenuModel.make(state(alerts: alerts), now: now)
        #expect(menu.alertItems.count == 3)
        #expect(menu.moreAlertsNote == "2 More in Dashboard")
    }

    @Test func noOverflowNoteForThreeOrFewer() {
        #expect(MenuModel.make(state(alerts: [caution]), now: now).moreAlertsNote == nil)
    }
}
