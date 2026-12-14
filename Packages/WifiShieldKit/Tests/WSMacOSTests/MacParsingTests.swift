#if os(macOS)
import CoreWLAN
import Testing
import WSCore
@testable import WSMacOS

@Suite struct SecurityMappingTests {
    @Test(arguments: [
        (CWSecurity.none, WiFiSecurity.open),
        (.WEP, .wep), (.dynamicWEP, .wep),
        (.wpaPersonal, .wpaPersonal), (.wpaPersonalMixed, .wpaPersonal),
        (.wpa2Personal, .wpa2Personal), (.personal, .wpa2Personal),
        (.wpa3Personal, .wpa3Personal), (.wpa3Transition, .wpa2wpa3Transition),
        (.wpaEnterprise, .wpaEnterprise), (.wpaEnterpriseMixed, .wpaEnterprise),
        (.wpa2Enterprise, .wpa2Enterprise), (.enterprise, .wpa2Enterprise),
        (.wpa3Enterprise, .wpa3Enterprise),
        (.unknown, .unknown),
    ])
    func mapsConnectedSecurity(input: CWSecurity, expected: WiFiSecurity) {
        #expect(SecurityMapping.map(input) == expected)
    }

    /// Scan results expose `supportsSecurity(_:)`; pick the strongest mode the AP supports.
    @Test func scanPicksStrongestSupportedMode() {
        let supported: Set<CWSecurity> = [.wpa2Personal, .wpa3Personal, .wpa3Transition]
        #expect(SecurityMapping.mapScan { supported.contains($0) } == .wpa2wpa3Transition)
    }

    @Test func scanEnterpriseBeatsPersonal() {
        let supported: Set<CWSecurity> = [.wpa2Personal, .wpa2Enterprise]
        #expect(SecurityMapping.mapScan { supported.contains($0) } == .wpa2Enterprise)
    }

    @Test func scanOpenNetwork() {
        #expect(SecurityMapping.mapScan { $0 == .none } == .open)
    }

    @Test func scanNothingSupportedIsUnknown() {
        #expect(SecurityMapping.mapScan { _ in false } == .unknown)
    }
}

@Suite struct DynamicStoreParserTests {
    // Shapes copied from a real `SCDynamicStoreCopyValue` dump on macOS 27.
    let globalIPv4: [String: Any] = ["PrimaryInterface": "en0", "PrimaryService": "47ADDCEB", "Router": "192.168.1.1"]
    let globalDNS: [String: Any] = ["ServerAddresses": ["8.8.8.8", "8.8.4.4"], "__FLAGS__": 2]
    let interfaceIPv4: [String: Any] = ["Addresses": ["192.168.1.56"], "SubnetMasks": ["255.255.255.0"], "BroadcastAddresses": ["192.168.1.255"]]

    @Test func parsesRouterDNSAndSubnet() {
        let state = DynamicStoreParser.parse(globalIPv4: globalIPv4, globalDNS: globalDNS, interfaceIPv4: interfaceIPv4)
        #expect(state.primaryInterface == "en0")
        #expect(state.gatewayIP == "192.168.1.1")
        #expect(state.dnsServers == ["8.8.8.8", "8.8.4.4"])
        #expect(state.subnet == "192.168.1.0/24")
    }

    @Test func missingDictionariesGiveEmptyState() {
        let state = DynamicStoreParser.parse(globalIPv4: nil, globalDNS: nil, interfaceIPv4: nil)
        #expect(state.primaryInterface == nil)
        #expect(state.gatewayIP == nil)
        #expect(state.dnsServers.isEmpty)
        #expect(state.subnet == nil)
    }

    @Test func wrongValueTypesAreIgnored() {
        let state = DynamicStoreParser.parse(globalIPv4: ["Router": 42], globalDNS: ["ServerAddresses": "8.8.8.8"], interfaceIPv4: ["Addresses": "x"])
        #expect(state.gatewayIP == nil)
        #expect(state.dnsServers.isEmpty)
        #expect(state.subnet == nil)
    }

    @Test func collectsServiceInterfaceNames() {
        let services: [[String: Any]] = [["InterfaceName": "en0"], ["InterfaceName": "utun4"], ["Addresses": ["10.0.0.2"]]]
        #expect(DynamicStoreParser.serviceInterfaces(services) == ["en0", "utun4"])
    }
}
#endif
