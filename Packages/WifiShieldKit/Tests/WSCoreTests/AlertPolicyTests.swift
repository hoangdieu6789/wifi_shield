import Testing
@testable import WSCore

@Suite struct AlertPolicyTests {
    let policy = AlertPolicy()
    let untrusted = AlertContext(isTrusted: false, vpn: .inactive, connectedBSSID: "aa:bb:cc:00:00:01")

    func assess(_ kind: FindingKind, _ context: AlertContext, evidence: [Evidence] = []) -> Alert? {
        policy.assess([Finding(kind: kind, evidence: evidence)], context: context).first
    }

    // MARK: open / weak networks

    @Test func openUntrustedNetworkIsCautionAndAdvisesVPN() {
        let alert = assess(.openNetwork, untrusted)
        #expect(alert?.severity == .caution)
        #expect(alert?.advice == .enableVPN)
    }

    @Test func openTrustedNetworkIsOnlyInfo() {
        var context = untrusted
        context.isTrusted = true
        #expect(assess(.openNetwork, context)?.severity == .info)
    }

    @Test func openNetworkUnderFullTunnelVPNIsInfoWithoutAdvice() {
        var context = untrusted
        context.vpn = .fullTunnel(interface: "utun4")
        let alert = assess(.openNetwork, context)
        #expect(alert?.severity == .info)
        #expect(alert?.advice == AlertAdvice.none)
    }

    /// A split tunnel protects only company traffic, so it does not lower severity.
    @Test func splitTunnelVPNDoesNotLowerSeverity() {
        var context = untrusted
        context.vpn = .splitTunnel(interface: "utun4")
        #expect(assess(.openNetwork, context)?.severity == .caution)
    }

    // MARK: attacks

    @Test func evilTwinIsDangerAndAdvisesDisconnect() {
        let alert = assess(.evilTwinSuspected, untrusted)
        #expect(alert?.severity == .danger)
        #expect(alert?.advice == .disconnect)
    }

    /// Evil twins target exactly the networks users trust, so trust must not hide them.
    @Test func trustDoesNotLowerEvilTwin() {
        var context = untrusted
        context.isTrusted = true
        #expect(assess(.evilTwinSuspected, context)?.severity == .danger)
    }

    @Test func fullTunnelVPNLowersEvilTwinToCaution() {
        var context = untrusted
        context.vpn = .fullTunnel(interface: "utun4")
        #expect(assess(.evilTwinSuspected, context)?.severity == .caution)
    }

    @Test func downgradedTwinNearbyIsCautionAndAdvisesNotToConnect() {
        let evidence = [Evidence.securityDowngrade(ssid: "HomeNet", expected: .wpa2Personal, observed: .open, bssid: "de:ad:be:ef:00:01")]
        let alert = assess(.securityDowngrade, untrusted, evidence: evidence)
        #expect(alert?.severity == .caution)
        #expect(alert?.advice == .doNotConnect)
    }

    @Test func connectedToDowngradedTwinIsDanger() {
        let evidence = [Evidence.securityDowngrade(ssid: "HomeNet", expected: .wpa2Personal, observed: .open, bssid: "aa:bb:cc:00:00:01")]
        let alert = assess(.securityDowngrade, untrusted, evidence: evidence)
        #expect(alert?.severity == .danger)
        #expect(alert?.advice == .disconnect)
    }

    @Test func arpSpoofIsDangerButBareGatewayChangeIsCaution() {
        #expect(assess(.arpSpoofSuspected, untrusted)?.severity == .danger)
        #expect(assess(.gatewayMACChanged, untrusted)?.severity == .caution)
    }

    /// Some home ISPs redirect NXDOMAIN to ad pages: still worth knowing, but not an emergency.
    @Test func dnsHijackIsDangerUntrustedAndCautionTrusted() {
        #expect(assess(.dnsHijack, untrusted)?.severity == .danger)
        var context = untrusted
        context.isTrusted = true
        #expect(assess(.dnsHijack, context)?.severity == .caution)
    }

    // MARK: overall status

    @Test func overallSeverityIsTheHighest() {
        let alerts = policy.assess([Finding(kind: .openNetwork), Finding(kind: .arpSpoofSuspected)], context: untrusted)
        #expect(AlertPolicy.overall(alerts) == .danger)
    }

    @Test func noAlertsMeansSafe() {
        #expect(AlertPolicy.overall([]) == .safe)
    }
}
