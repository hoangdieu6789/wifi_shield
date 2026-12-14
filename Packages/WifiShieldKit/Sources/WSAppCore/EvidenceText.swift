import WSCore

/// Readable evidence for the Dashboard (technical terms allowed here, unlike `AlertCopy`).
public enum EvidenceText {
    public static func describe(_ evidence: Evidence) -> String {
        switch evidence {
        case .changed(let field, let expected, let observed):
            let what = switch field {
            case .gatewayIP: "Router address"
            case .gatewayMAC: "Router hardware address"
            case .subnet: "Network range"
            case .dnsServers: "DNS servers"
            }
            return "\(what) changed from \(expected) to \(observed)"
        case .securityDowngrade(let ssid, let expected, let observed, let bssid):
            let source = bssid.map { "access point \($0)" } ?? "a copy"
            return "“\(ssid)” uses \(MenuModel.securityLabel(expected)), but \(source) offers \(MenuModel.securityLabel(observed))"
        case .dnsCanaryResolved(let addresses):
            return "A made-up web address was answered with \(addresses.joined(separator: ", "))"
        }
    }
}
