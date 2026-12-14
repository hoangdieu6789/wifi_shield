#if os(macOS)
import CoreWLAN
import Foundation
import SystemConfiguration
import WSCore

/// Raw Wi-Fi radio facts that are readable even without Location permission.
public struct WiFiRadioReading: Sendable, Equatable {
    public var interfaceName: String?
    public var powerOn: Bool
    public var security: WiFiSecurity
    public var rssi: Int
    public var channel: Int?
    /// SSID/BSSID are nil unless the process has Location permission (macOS 14+).
    public var identityAvailable: Bool
    public var scanCacheCount: Int
}

/// Reads the current network state. Read-only: never scans actively, never changes configuration.
public struct MacSnapshotProvider {
    public init() {}

    public func radio() -> WiFiRadioReading {
        let interface = CWWiFiClient.shared().interface()
        return WiFiRadioReading(
            interfaceName: interface?.interfaceName,
            powerOn: interface?.powerOn() ?? false,
            security: interface.map { SecurityMapping.map($0.security()) } ?? .unknown,
            rssi: interface?.rssiValue() ?? 0,
            channel: interface?.wlanChannel()?.channelNumber,
            identityAvailable: interface?.ssid() != nil,
            scanCacheCount: interface?.cachedScanResults()?.count ?? 0
        )
    }

    public func snapshot() -> NetworkSnapshot {
        let interface = CWWiFiClient.shared().interface()
        var connected: ConnectedNetwork?
        if let interface, let ssid = interface.ssid(), let bssid = interface.bssid() {
            connected = ConnectedNetwork(ssid: ssid, bssid: bssid, security: SecurityMapping.map(interface.security()))
        }
        // Uses the OS scan cache only; an active scan would take the radio off-channel.
        let nearby = (interface?.cachedScanResults() ?? []).map { network in
            ScannedNetwork(ssid: network.ssid, bssid: network.bssid, security: SecurityMapping.mapScan { network.supportsSecurity($0) })
        }
        let state = dynamicStoreState()
        return NetworkSnapshot(
            connected: connected,
            gateway: state.gatewayIP.map { GatewayInfo(ip: $0, mac: nil) },  // MAC needs root (helper, v0.3)
            subnet: state.subnet,
            dnsServers: state.dnsServers,
            nearby: nearby
        )
    }

    public func vpnState() -> VPNState {
        guard let store = SCDynamicStoreCreate(nil, "WifiShield" as CFString, nil, nil) else { return .inactive }
        let primary = (SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any])?["PrimaryInterface"] as? String
        let keys = SCDynamicStoreCopyKeyList(store, "State:/Network/Service/.*/IPv4" as CFString) as? [String] ?? []
        let services = keys.compactMap { SCDynamicStoreCopyValue(store, $0 as CFString) as? [String: Any] }
        return VPNStateClassifier.classify(primaryInterface: primary, serviceInterfaces: DynamicStoreParser.serviceInterfaces(services))
    }

    public func dynamicStoreState() -> DynamicStoreState {
        guard let store = SCDynamicStoreCreate(nil, "WifiShield" as CFString, nil, nil) else {
            return DynamicStoreParser.parse(globalIPv4: nil, globalDNS: nil, interfaceIPv4: nil)
        }
        func value(_ key: String) -> [String: Any]? {
            SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any]
        }
        let global = value("State:/Network/Global/IPv4")
        let primary = global?["PrimaryInterface"] as? String
        return DynamicStoreParser.parse(
            globalIPv4: global,
            globalDNS: value("State:/Network/Global/DNS"),
            interfaceIPv4: primary.flatMap { value("State:/Network/Interface/\($0)/IPv4") }
        )
    }
}
#endif
