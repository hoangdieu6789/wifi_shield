import Foundation
import WSCore

public enum MonitorPhase: Sendable, Equatable {
    case notConnected
    case checking
    case ready
}

/// Everything the UI needs to know about the current network, produced by `NetworkMonitor`.
public struct MonitorState: Sendable, Equatable {
    public var phase: MonitorPhase
    /// Nil when macOS hides the name (no Location permission).
    public var ssid: String?
    public var security: WiFiSecurity
    public var routerIP: String?
    public var vpn: VPNState
    /// Most severe first.
    public var alerts: [Alert]
    public var isTrusted: Bool
    public var lastChecked: Date?

    public init(phase: MonitorPhase, ssid: String?, security: WiFiSecurity, routerIP: String?, vpn: VPNState,
                alerts: [Alert], isTrusted: Bool, lastChecked: Date?) {
        self.phase = phase
        self.ssid = ssid
        self.security = security
        self.routerIP = routerIP
        self.vpn = vpn
        self.alerts = alerts
        self.isTrusted = isTrusted
        self.lastChecked = lastChecked
    }

    public static let initial = MonitorState(phase: .checking, ssid: nil, security: .unknown, routerIP: nil,
                                             vpn: .inactive, alerts: [], isTrusted: false, lastChecked: nil)
}

public enum DisplayStatus: String, Sendable {
    case safe, caution, danger, limited, checking, off
}

public enum MenuAction: Sendable, Equatable {
    case openWiFiSettings
    case openVPNSettings
    case iChangedMyRouter
    case showDetails
    case muteOnThisNetwork
    case allowLocationAccess

    public var title: String {
        switch self {
        case .openWiFiSettings: "Open Wi-Fi Settings…"
        case .openVPNSettings: "Open VPN Settings…"
        case .iChangedMyRouter: "I Changed My Router"
        case .showDetails: "Show Details…"
        case .muteOnThisNetwork: "Don't Warn Me on This Network"
        case .allowLocationAccess: "Allow Location Access…"
        }
    }
}

/// The menu bar menu as plain data (see docs/ui-design.md §3.1). SwiftUI only renders it.
public struct MenuModel: Sendable, Equatable {
    public struct Header: Sendable, Equatable {
        public var title: String
        public var subtitle: String
    }
    public struct AlertItem: Sendable, Equatable {
        public var alert: Alert
        public var title: String
        public var symbol: String
        public var actions: [MenuAction]
    }
    public struct Trust: Sendable, Equatable {
        public var isOn: Bool
        public var isEnabled: Bool
    }

    public var status: DisplayStatus
    public var header: Header
    public var infoLines: [String]
    public var extraAction: MenuAction?
    public var alertItems: [AlertItem]
    public var moreAlertsNote: String?
    public var trust: Trust
    public var checkNowEnabled: Bool

    public var menuBarSymbol: String { Self.symbol(for: status) }
    public var accessibilityLabel: String { "WifiShield, \(status.rawValue)" }

    static let maxAlerts = 3

    public static func make(_ state: MonitorState, now: Date) -> MenuModel {
        let status = displayStatus(state)
        let items = state.alerts.prefix(maxAlerts).map { alert in
            AlertItem(alert: alert,
                      title: AlertCopy.make(for: alert, ssid: state.ssid).menuTitle,
                      symbol: symbol(for: alert.severity),
                      actions: actions(for: alert))
        }
        let overflow = state.alerts.count - maxAlerts

        var info: [String] = []
        if state.phase != .notConnected {
            info.append("\(state.ssid ?? "Name Hidden") · \(securityLabel(state.security))")
            info.append("Router \(state.routerIP ?? "—") · \(vpnLabel(state.vpn))")
        }

        let extra: MenuAction? = switch status {
        case .off: .openWiFiSettings
        case _ where state.phase == .ready && state.ssid == nil: .allowLocationAccess
        default: nil
        }

        return MenuModel(
            status: status,
            header: Header(title: headerTitle(status), subtitle: subtitle(status, state: state, now: now)),
            infoLines: info,
            extraAction: extra,
            alertItems: Array(items),
            moreAlertsNote: overflow > 0 ? "\(overflow) More in Dashboard" : nil,
            trust: Trust(isOn: state.isTrusted, isEnabled: state.ssid != nil && status != .danger && state.phase == .ready),
            checkNowEnabled: state.phase == .ready
        )
    }

    static func displayStatus(_ state: MonitorState) -> DisplayStatus {
        switch state.phase {
        case .notConnected: return .off
        case .checking: return .checking
        case .ready:
            switch AlertPolicy.overall(state.alerts) {
            case .danger: return .danger
            case .caution: return .caution
            case .safe, .info: return state.ssid == nil ? .limited : .safe
            }
        }
    }

    public static func actions(for alert: Alert) -> [MenuAction] {
        var actions: [MenuAction] = []
        if alert.kind == .evilTwinSuspected {
            actions = [.openWiFiSettings, .iChangedMyRouter]
        } else {
            switch alert.advice {
            case .disconnect: actions = [.openWiFiSettings]
            case .enableVPN: actions = [.openVPNSettings]
            case .doNotConnect, .none: actions = []
            }
        }
        return actions + [.showDetails, .muteOnThisNetwork]
    }

    public static func symbol(for status: DisplayStatus) -> String {
        switch status {
        case .safe: "checkmark.shield"
        case .caution: "exclamationmark.shield"
        case .danger: "xmark.shield.fill"
        case .limited: "shield.lefthalf.filled"
        case .checking: "shield"
        case .off: "shield.slash"
        }
    }

    static func symbol(for severity: Severity) -> String {
        switch severity {
        case .danger: "xmark.shield.fill"
        case .caution: "exclamationmark.shield"
        case .info, .safe: "info.circle"
        }
    }

    static func headerTitle(_ status: DisplayStatus) -> String {
        switch status {
        case .safe: "This Network Looks Safe"
        case .caution: "Be Careful on This Network"
        case .danger: "This Network May Be Under Attack"
        case .limited: "Some Checks Are Off"
        case .checking: "Checking This Network…"
        case .off: "Not Connected to Wi-Fi"
        }
    }

    static func subtitle(_ status: DisplayStatus, state: MonitorState, now: Date) -> String {
        switch status {
        case .checking: return "Testing login page and DNS"
        case .off: return "Turn on Wi-Fi to start checking"
        case .limited: return "Network names are hidden by macOS"
        default:
            guard let last = state.lastChecked else { return "Not checked yet" }
            let minutes = Int(now.timeIntervalSince(last) / 60)
            if minutes < 1 { return "Checked just now" }
            if minutes < 60 { return "Checked \(minutes) min ago" }
            return "Checked \(minutes / 60) hr ago"
        }
    }

    public static func securityLabel(_ security: WiFiSecurity) -> String {
        switch security {
        case .open: "Open"
        case .wep: "WEP"
        case .wpaPersonal: "WPA Personal"
        case .wpa2Personal: "WPA2 Personal"
        case .wpa3Personal: "WPA3 Personal"
        case .wpa2wpa3Transition: "WPA2/WPA3 Personal"
        case .wpaEnterprise: "WPA Enterprise"
        case .wpa2Enterprise: "WPA2 Enterprise"
        case .wpa3Enterprise: "WPA3 Enterprise"
        case .unknown: "Unknown Security"
        }
    }

    static func vpnLabel(_ vpn: VPNState) -> String {
        switch vpn {
        case .inactive: "VPN Off"
        case .fullTunnel: "VPN On"
        case .splitTunnel: "VPN On (Some Traffic)"
        }
    }
}
