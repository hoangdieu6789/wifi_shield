import Testing
@testable import WSCore

@Suite struct DNSHijackDetectorTests {
    let detector = DNSHijackDetector()

    @Test func canaryResolvingWhileOnlineIsHijack() {
        let findings = detector.evaluate(canary: .resolved(["203.0.113.7"]), captive: .online)
        #expect(findings == [Finding(kind: .dnsHijack, evidence: [.dnsCanaryResolved(addresses: ["203.0.113.7"])])])
    }

    @Test(arguments: [CaptiveState.portal, .probing, .unknown])
    func canaryResolvingBeforeOnlineIsExpected(state: CaptiveState) {
        #expect(detector.evaluate(canary: .resolved(["10.0.0.1"]), captive: state).isEmpty)
    }

    @Test func nxdomainIsHealthy() {
        #expect(detector.evaluate(canary: .nxdomain, captive: .online).isEmpty)
    }

    @Test func failedLookupTellsNothing() {
        #expect(detector.evaluate(canary: .failed, captive: .online).isEmpty)
    }

    @Test func resolvedWithNoAddressesIsTreatedAsNXDOMAIN() {
        #expect(detector.evaluate(canary: .resolved([]), captive: .online).isEmpty)
    }
}

@Suite struct DNSCanaryTests {
    @Test func canaryNamesAreRandom() {
        #expect(DNSCanary.makeHostname() != DNSCanary.makeHostname())
    }

    /// Two labels with a random TLD: the query must reach the network's resolver (reserved names
    /// like ".invalid" may be answered locally) and must not belong to any real zone owner.
    @Test func canaryHasRandomLabelAndRandomAlphabeticTLD() {
        let labels = DNSCanary.makeHostname().split(separator: ".")
        #expect(labels.count == 2)
        #expect((10...20).contains(labels[0].count))
        #expect(labels[0].allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber) })
        #expect((8...12).contains(labels[1].count))
        #expect(labels[1].allSatisfy { $0.isASCII && $0.isLowercase })
    }
}
