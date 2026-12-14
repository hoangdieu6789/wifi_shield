import Testing
import WSCore
@testable import WSAppCore

@Suite struct AlertCopyTests {
    func alert(_ kind: FindingKind, _ severity: Severity = .danger, _ advice: AlertAdvice = .disconnect, evidence: [Evidence] = []) -> Alert {
        Alert(kind: kind, severity: severity, advice: advice, evidence: evidence)
    }

    @Test func evilTwinCopyNamesTheNetworkAndSaysWhatToDo() {
        let copy = AlertCopy.make(for: alert(.evilTwinSuspected), ssid: "HomeNet")
        #expect(copy.title == "Possible fake Wi-Fi: “HomeNet”")
        #expect(copy.body == "This “HomeNet” uses a different router than usual. Don't enter passwords. Disconnect now.")
        #expect(copy.menuTitle == "Possible Fake Wi-Fi — Disconnect Now")
    }

    @Test func openNetworkAdvisesVPN() {
        let copy = AlertCopy.make(for: alert(.openNetwork, .caution, .enableVPN), ssid: "Cafe")
        #expect(copy.title == "Open network: “Cafe”")
        #expect(copy.body == "People nearby can see traffic that isn't encrypted. Turn on your VPN.")
        #expect(copy.menuTitle == "Open Network — Turn On Your VPN")
    }

    /// Under a full-tunnel VPN the policy drops the advice; the copy must reassure instead of nag.
    @Test func openNetworkUnderVPNReassures() {
        let copy = AlertCopy.make(for: alert(.openNetwork, .info, AlertAdvice.none), ssid: "Cafe")
        #expect(copy.body == "People nearby can see traffic that isn't encrypted. Your VPN protects your traffic.")
        #expect(copy.menuTitle == "Open Network — Your VPN Protects You")
    }

    /// A nearby twin is about another network: name the copied network, not the one we are on.
    @Test func nearbyDowngradeNamesTheCopiedNetwork() {
        let evidence = [Evidence.securityDowngrade(ssid: "HomeNet", expected: .wpa2Personal, observed: .open, bssid: "de:ad:be:ef:00:01")]
        let copy = AlertCopy.make(for: alert(.securityDowngrade, .caution, .doNotConnect, evidence: evidence), ssid: "Cafe")
        #expect(copy.title == "Fake copy of “HomeNet” nearby")
        #expect(copy.menuTitle == "Fake Copy of “HomeNet” Nearby — Don't Join It Here")
    }

    @Test func missingNetworkNameFallsBackToThisNetwork() {
        let copy = AlertCopy.make(for: alert(.dnsHijack), ssid: nil)
        #expect(copy.title == "Web addresses are being redirected on this network")
    }

    static let allKinds: [FindingKind] = [.openNetwork, .weakEncryption, .evilTwinSuspected, .securityDowngrade, .gatewayMACChanged, .arpSpoofSuspected, .dnsHijack]

    @Test(arguments: allKinds)
    func everyKindHasPlainLanguageCopy(kind: FindingKind) {
        let copy = AlertCopy.make(for: alert(kind), ssid: "Net")
        for text in [copy.title, copy.body, copy.menuTitle] {
            #expect(!text.isEmpty)
            for jargon in ["ARP", "BSSID", "NXDOMAIN", "DNS", "MAC", "SSID"] {
                #expect(!text.contains(jargon), "\(kind): “\(text)” contains \(jargon)")
            }
        }
        #expect(copy.body.hasSuffix("."))
    }
}
