import Testing
@testable import WSCore

@Suite struct SubnetTests {
    @Test(arguments: [
        ("192.168.1.56", "255.255.255.0", "192.168.1.0/24"),
        ("10.20.30.40", "255.255.0.0", "10.20.0.0/16"),
        ("172.16.5.130", "255.255.255.128", "172.16.5.128/25"),
        ("100.64.0.9", "255.255.255.255", "100.64.0.9/32"),
    ])
    func computesCIDR(address: String, mask: String, expected: String) {
        #expect(Subnet.cidr(address: address, mask: mask) == expected)
    }

    @Test func rejectsNonContiguousMask() {
        #expect(Subnet.cidr(address: "192.168.1.56", mask: "255.0.255.0") == nil)
    }

    @Test(arguments: [("192.168.1", "255.255.255.0"), ("192.168.1.300", "255.255.255.0"), ("abc", "255.255.255.0"), ("192.168.1.1", "")])
    func rejectsMalformedInput(address: String, mask: String) {
        #expect(Subnet.cidr(address: address, mask: mask) == nil)
    }
}
