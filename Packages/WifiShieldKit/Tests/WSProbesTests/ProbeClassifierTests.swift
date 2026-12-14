import Foundation
import Testing
import WSCore
@testable import WSProbes

@Suite struct CaptiveResponseClassifierTests {
    static let appleSuccess = "<HTML><HEAD><TITLE>Success</TITLE></HEAD><BODY>Success</BODY></HTML>"

    @Test func appleSuccessPageIsExpected() {
        #expect(CaptiveResponseClassifier.classify(status: 200, body: Self.appleSuccess) == .expectedResponse)
    }

    @Test func trailingWhitespaceIsTolerated() {
        #expect(CaptiveResponseClassifier.classify(status: 200, body: Self.appleSuccess + "\n") == .expectedResponse)
    }

    @Test(arguments: [301, 302, 303, 307, 308, 511])
    func redirectsAndAuthRequiredAreInterception(status: Int) {
        #expect(CaptiveResponseClassifier.classify(status: status, body: "") == .intercepted)
    }

    @Test func replacedBodyIsInterception() {
        let portal = "<html><body><form action='/login'>Welcome to Hotel WiFi</form></body></html>"
        #expect(CaptiveResponseClassifier.classify(status: 200, body: portal) == .intercepted)
    }

    /// A portal that embeds the success text in its own page must not pass.
    @Test func successTextInsideOtherPageIsInterception() {
        let page = "<html><body>\(Self.appleSuccess)<form/></body></html>"
        #expect(CaptiveResponseClassifier.classify(status: 200, body: page) == .intercepted)
    }

    @Test func transportErrorIsFailed() {
        #expect(CaptiveResponseClassifier.classify(status: nil, body: nil) == .failed)
    }

    @Test func serverErrorIsFailed() {
        #expect(CaptiveResponseClassifier.classify(status: 503, body: "") == .failed)
    }
}

@Suite struct DNSCanaryLookupTests {
    @Test func successWithAddressesIsResolved() {
        #expect(DNSCanaryLookup.result(gaiError: 0, addresses: ["198.51.100.1"]) == .resolved(["198.51.100.1"]))
    }

    @Test func noNameIsNXDOMAIN() {
        #expect(DNSCanaryLookup.result(gaiError: EAI_NONAME, addresses: []) == .nxdomain)
    }

    @Test func successWithoutAddressesIsNXDOMAIN() {
        #expect(DNSCanaryLookup.result(gaiError: 0, addresses: []) == .nxdomain)
    }

    @Test(arguments: [EAI_AGAIN, EAI_FAIL, EAI_SYSTEM])
    func otherErrorsAreFailed(code: Int32) {
        #expect(DNSCanaryLookup.result(gaiError: code, addresses: []) == .failed)
    }
}
