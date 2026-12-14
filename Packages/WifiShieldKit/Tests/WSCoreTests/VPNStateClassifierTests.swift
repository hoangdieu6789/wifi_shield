import Testing
@testable import WSCore

@Suite struct VPNStateClassifierTests {
    @Test func noTunnelServiceMeansNoVPN() {
        let state = VPNStateClassifier.classify(primaryInterface: "en0", serviceInterfaces: ["en0"])
        #expect(state == .inactive)
    }

    @Test func tunnelAsPrimaryInterfaceMeansFullTunnel() {
        let state = VPNStateClassifier.classify(primaryInterface: "utun4", serviceInterfaces: ["en0", "utun4"])
        #expect(state == .fullTunnel(interface: "utun4"))
    }

    @Test(arguments: ["ipsec0", "ppp0"])
    func ipsecAndPPPPrimaryAreFullTunnel(name: String) {
        let state = VPNStateClassifier.classify(primaryInterface: name, serviceInterfaces: ["en0", name])
        #expect(state == .fullTunnel(interface: name))
    }

    @Test func tunnelServiceThatIsNotPrimaryMeansSplitTunnel() {
        let state = VPNStateClassifier.classify(primaryInterface: "en0", serviceInterfaces: ["en0", "utun7"])
        #expect(state == .splitTunnel(interface: "utun7"))
    }

    /// macOS keeps several utun interfaces for system services (Private Relay, Continuity).
    /// They have no network service, so they must not count as a VPN.
    @Test func systemUtunWithoutServiceIsIgnored() {
        let state = VPNStateClassifier.classify(primaryInterface: "en0", serviceInterfaces: ["en0"])
        #expect(state == .inactive)
    }

    @Test func noPrimaryInterfaceMeansNoVPN() {
        #expect(VPNStateClassifier.classify(primaryInterface: nil, serviceInterfaces: []) == .inactive)
    }
}
