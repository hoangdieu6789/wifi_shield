/// What WifiShield learned locally about a network the user has used before.
public struct NetworkFingerprint: Sendable, Equatable, Codable {
    public var ssid: String
    public var security: WiFiSecurity
    public var knownBSSIDs: Set<String>
    public var gatewayIP: String?
    public var gatewayMAC: String?
    public var subnet: String?
    public var dnsServers: Set<String>

    public init(
        ssid: String,
        security: WiFiSecurity,
        knownBSSIDs: Set<String>,
        gatewayIP: String?,
        gatewayMAC: String?,
        subnet: String?,
        dnsServers: Set<String>
    ) {
        self.ssid = ssid
        self.security = security
        self.knownBSSIDs = knownBSSIDs
        self.gatewayIP = gatewayIP
        self.gatewayMAC = gatewayMAC
        self.subnet = subnet
        self.dnsServers = dnsServers
    }
}
