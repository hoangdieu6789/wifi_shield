import WSCore

/// User-facing text for an alert. Plain words, network name in quotes, one action at the end.
/// Technical evidence (addresses, BSSIDs) belongs in the Dashboard, never here.
public struct AlertCopy: Sendable, Equatable {
    /// Notification title / dashboard heading (sentence case).
    public var title: String
    /// One or two sentences ending with the advice.
    public var body: String
    /// Menu item title (title case), "<what> — <action>".
    public var menuTitle: String

    public static func make(for alert: Alert, ssid: String?) -> AlertCopy {
        let name = ssid.map { "“\($0)”" }
        let onName = name.map { "on \($0)" } ?? "on this network"
        let advice = adviceSentence(alert.advice)
        let action = adviceTitle(alert.advice)

        switch alert.kind {
        case .openNetwork:
            return AlertCopy(
                title: "Open network: \(name ?? "this network")",
                body: "People nearby can see traffic that isn't encrypted. \(advice)",
                menuTitle: "Open Network — \(action)")
        case .weakEncryption:
            return AlertCopy(
                title: "Weak encryption: \(name ?? "this network")",
                body: "This network uses old encryption that is easy to break. \(advice)",
                menuTitle: "Weak Encryption — \(action)")
        case .evilTwinSuspected:
            return AlertCopy(
                title: "Possible fake Wi-Fi: \(name ?? "this network")",
                body: "This \(name ?? "network") uses a different router than usual. Don't enter passwords. \(advice)",
                menuTitle: "Possible Fake Wi-Fi — \(action)")
        case .securityDowngrade:
            let copied = downgradedSSID(alert).map { "“\($0)”" } ?? name ?? "a known network"
            if alert.advice == .doNotConnect {
                return AlertCopy(
                    title: "Fake copy of \(copied) nearby",
                    body: "A network named \(copied) with weaker security is nearby. \(advice)",
                    menuTitle: "Fake Copy of \(copied) Nearby — \(action)")
            }
            return AlertCopy(
                title: "\(copied) is not secured like before",
                body: "It used stronger security before. \(advice)",
                menuTitle: "Weaker Security on \(copied) — \(action)")
        case .gatewayMACChanged:
            return AlertCopy(
                title: "Router changed \(onName)",
                body: "The router's hardware address changed during this session. \(advice)",
                menuTitle: "Router Changed — \(action)")
        case .arpSpoofSuspected:
            return AlertCopy(
                title: "Traffic may be intercepted \(onName)",
                body: "Another device is pretending to be the router. \(advice)",
                menuTitle: "Traffic May Be Intercepted — \(action)")
        case .dnsHijack:
            return AlertCopy(
                title: "Web addresses are being redirected \(onName)",
                body: "Sites may be fake. Don't log in to anything on this network. \(advice)",
                menuTitle: "Web Addresses Redirected — \(action)")
        }
    }

    static func adviceSentence(_ advice: AlertAdvice) -> String {
        switch advice {
        case .disconnect: "Disconnect now."
        case .enableVPN: "Turn on your VPN."
        case .doNotConnect: "Don't join it here."
        case .none: "Your VPN protects your traffic."
        }
    }

    static func adviceTitle(_ advice: AlertAdvice) -> String {
        switch advice {
        case .disconnect: "Disconnect Now"
        case .enableVPN: "Turn On Your VPN"
        case .doNotConnect: "Don't Join It Here"
        case .none: "Your VPN Protects You"
        }
    }

    private static func downgradedSSID(_ alert: Alert) -> String? {
        for case .securityDowngrade(let ssid, _, _, _) in alert.evidence { return ssid }
        return nil
    }
}
