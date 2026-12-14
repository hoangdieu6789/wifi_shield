/// Read-only view of whether a system VPN is carrying traffic. Used only to tune alert wording/severity.
public enum VPNState: Sendable, Equatable {
    case inactive
    /// The default route goes through the tunnel: all traffic is protected.
    case fullTunnel(interface: String)
    /// A tunnel has an address but is not the default route: only some traffic is protected.
    case splitTunnel(interface: String)
}

/// Classifies VPN state from SCDynamicStore data:
/// `State:/Network/Global/IPv4` → PrimaryInterface, and the InterfaceName of every
/// configured network service. System utun interfaces have no service, so they are ignored.
public enum VPNStateClassifier {
    private static let tunnelPrefixes = ["utun", "ipsec", "ppp"]

    public static func isTunnel(_ interface: String) -> Bool {
        tunnelPrefixes.contains { interface.hasPrefix($0) }
    }

    public static func classify(primaryInterface: String?, serviceInterfaces: [String]) -> VPNState {
        if let primary = primaryInterface, isTunnel(primary) {
            return .fullTunnel(interface: primary)
        }
        if let tunnel = serviceInterfaces.first(where: isTunnel) {
            return .splitTunnel(interface: tunnel)
        }
        return .inactive
    }
}
