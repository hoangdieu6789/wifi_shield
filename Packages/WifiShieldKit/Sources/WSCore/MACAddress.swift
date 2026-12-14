public enum MACAddress {
    /// Canonical form "00:1b:2c:0d:4e:5f". Accepts unpadded octets ("0:1b:…") as printed by macOS `arp`.
    /// Returns nil for anything that is not six hex octets.
    public static func normalize(_ raw: String) -> String? {
        let parts = raw.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 6 else { return nil }
        var octets: [String] = []
        for part in parts {
            guard (1...2).contains(part.count), let value = UInt8(part, radix: 16) else { return nil }
            octets.append(value < 16 ? "0" + String(value, radix: 16) : String(value, radix: 16))
        }
        return octets.joined(separator: ":")
    }
}
