#if os(macOS)
import WSCore

/// Network state read from SCDynamicStore, already converted to plain values.
public struct DynamicStoreState: Sendable, Equatable {
    public var primaryInterface: String?
    public var gatewayIP: String?
    public var subnet: String?
    public var dnsServers: [String]
}

/// Pure conversion of SCDynamicStore dictionaries. Unknown shapes are ignored, never trusted.
public enum DynamicStoreParser {
    /// - Parameters:
    ///   - globalIPv4: `State:/Network/Global/IPv4`
    ///   - globalDNS: `State:/Network/Global/DNS`
    ///   - interfaceIPv4: `State:/Network/Interface/<primary>/IPv4`
    public static func parse(globalIPv4: [String: Any]?, globalDNS: [String: Any]?, interfaceIPv4: [String: Any]?) -> DynamicStoreState {
        var subnet: String?
        if let address = (interfaceIPv4?["Addresses"] as? [String])?.first,
           let mask = (interfaceIPv4?["SubnetMasks"] as? [String])?.first {
            subnet = Subnet.cidr(address: address, mask: mask)
        }
        return DynamicStoreState(
            primaryInterface: globalIPv4?["PrimaryInterface"] as? String,
            gatewayIP: globalIPv4?["Router"] as? String,
            subnet: subnet,
            dnsServers: globalDNS?["ServerAddresses"] as? [String] ?? []
        )
    }

    /// InterfaceName of every `State:/Network/Service/*/IPv4` entry (input for `VPNStateClassifier`).
    public static func serviceInterfaces(_ services: [[String: Any]]) -> [String] {
        services.compactMap { $0["InterfaceName"] as? String }
    }
}
#endif
