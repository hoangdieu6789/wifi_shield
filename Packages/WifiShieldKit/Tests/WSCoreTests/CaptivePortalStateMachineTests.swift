import Testing
@testable import WSCore

@Suite struct CaptivePortalStateMachineTests {
    @Test func startsUnknown() {
        #expect(CaptivePortalStateMachine().state == .unknown)
    }

    @Test func joiningANetworkStartsProbing() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        #expect(machine.state == .probing)
    }

    @Test func expectedProbeResponseMeansOnline() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        machine.handle(.probe(.expectedResponse))
        #expect(machine.state == .online)
    }

    @Test func interceptedProbeMeansPortal() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        machine.handle(.probe(.intercepted))
        #expect(machine.state == .portal)
    }

    @Test func expectedResponseAfterPortalLoginMeansOnline() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        machine.handle(.probe(.intercepted))
        machine.handle(.probe(.expectedResponse))
        #expect(machine.state == .online)
    }

    /// Hotel/airport portals expire sessions; a new interception while online is a portal again.
    @Test func interceptionWhileOnlineMeansPortalAgain() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        machine.handle(.probe(.expectedResponse))
        machine.handle(.probe(.intercepted))
        #expect(machine.state == .portal)
    }

    @Test func failedProbeKeepsCurrentState() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        machine.handle(.probe(.expectedResponse))
        machine.handle(.probe(.failed))
        #expect(machine.state == .online)
    }

    @Test func rejoiningResetsToProbing() {
        var machine = CaptivePortalStateMachine()
        machine.handle(.joinedNetwork)
        machine.handle(.probe(.expectedResponse))
        machine.handle(.joinedNetwork)
        #expect(machine.state == .probing)
    }

    /// DNS/TLS interception is normal before portal login, so those findings only count when online.
    @Test(arguments: [CaptiveState.unknown, .probing, .portal])
    func interceptionFindingsAreNotTrustedUnlessOnline(state: CaptiveState) {
        #expect(state.interceptionFindingsAreMeaningful == false)
    }

    @Test func interceptionFindingsAreMeaningfulWhenOnline() {
        #expect(CaptiveState.online.interceptionFindingsAreMeaningful)
    }
}
