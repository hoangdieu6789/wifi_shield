/// Wi-Fi security mode as WifiShield understands it (mapped from CoreWLAN / NEHotspotNetwork).
public enum WiFiSecurity: String, Sendable, Codable, CaseIterable {
    case open
    case wep
    case wpaPersonal
    case wpa2Personal
    case wpa3Personal
    case wpa2wpa3Transition
    case wpaEnterprise
    case wpa2Enterprise
    case wpa3Enterprise
    case unknown
}

/// The Wi-Fi network the device is currently associated with.
public struct ConnectedNetwork: Sendable, Equatable, Codable {
    public var ssid: String
    public var bssid: String
    public var security: WiFiSecurity

    public init(ssid: String, bssid: String, security: WiFiSecurity) {
        self.ssid = ssid
        self.bssid = bssid
        self.security = security
    }
}

/// Point-in-time view of everything the sensors observed.
public struct NetworkSnapshot: Sendable, Equatable {
    public var connected: ConnectedNetwork?

    public init(connected: ConnectedNetwork?) {
        self.connected = connected
    }
}

public enum FindingKind: String, Sendable, Codable {
    case openNetwork
    case weakEncryption
}

/// A single piece of evidence produced by a detector. Alerts are derived from findings by the policy.
public struct Finding: Sendable, Equatable {
    public var kind: FindingKind

    public init(kind: FindingKind) {
        self.kind = kind
    }
}
