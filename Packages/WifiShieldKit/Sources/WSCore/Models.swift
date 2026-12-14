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

/// Default gateway of the Wi-Fi interface.
public struct GatewayInfo: Sendable, Equatable, Codable {
    public var ip: String
    /// Nil when not readable (macOS masks ARP entries for unprivileged processes; iOS always).
    public var mac: String?

    public init(ip: String, mac: String? = nil) {
        self.ip = ip
        self.mac = mac
    }
}

/// Point-in-time view of everything the sensors observed.
public struct NetworkSnapshot: Sendable, Equatable {
    public var connected: ConnectedNetwork?
    public var gateway: GatewayInfo?
    /// IPv4 subnet in CIDR notation, e.g. "192.168.1.0/24".
    public var subnet: String?
    public var dnsServers: [String]
    /// Networks from the OS scan cache (never from an active scan we trigger).
    public var nearby: [ScannedNetwork]
    /// LAN neighbor table, IP → MAC. Empty when not readable (needs root on macOS, never on iOS).
    public var neighbors: [String: String]

    public init(
        connected: ConnectedNetwork?,
        gateway: GatewayInfo? = nil,
        subnet: String? = nil,
        dnsServers: [String] = [],
        nearby: [ScannedNetwork] = [],
        neighbors: [String: String] = [:]
    ) {
        self.connected = connected
        self.gateway = gateway
        self.subnet = subnet
        self.dnsServers = dnsServers
        self.nearby = nearby
        self.neighbors = neighbors
    }
}

/// One entry of the Wi-Fi scan cache. SSID/BSSID are nil without Location permission.
public struct ScannedNetwork: Sendable, Equatable, Codable {
    public var ssid: String?
    public var bssid: String?
    public var security: WiFiSecurity

    public init(ssid: String?, bssid: String?, security: WiFiSecurity) {
        self.ssid = ssid
        self.bssid = bssid
        self.security = security
    }
}

public enum FindingKind: String, Sendable, Codable {
    case openNetwork
    case weakEncryption
    case evilTwinSuspected
    case securityDowngrade
    case gatewayMACChanged
    case arpSpoofSuspected
    case dnsHijack
}

public enum FingerprintField: String, Sendable, Codable {
    case gatewayIP
    case gatewayMAC
    case subnet
    case dnsServers
}

/// Human-presentable proof attached to a finding.
public enum Evidence: Sendable, Equatable {
    case changed(field: FingerprintField, expected: String, observed: String)
    case securityDowngrade(ssid: String, expected: WiFiSecurity, observed: WiFiSecurity, bssid: String?)
    case dnsCanaryResolved(addresses: [String])
}

/// A single piece of evidence produced by a detector. Alerts are derived from findings by the policy.
public struct Finding: Sendable, Equatable {
    public var kind: FindingKind
    public var evidence: [Evidence]

    public init(kind: FindingKind, evidence: [Evidence] = []) {
        self.kind = kind
        self.evidence = evidence
    }
}
