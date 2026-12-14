public enum Subnet {
    /// "192.168.1.56" + "255.255.255.0" → "192.168.1.0/24". Nil for malformed input or non-contiguous masks.
    public static func cidr(address: String, mask: String) -> String? {
        guard let ip = ipv4(address), let maskValue = ipv4(mask) else { return nil }
        let prefix = maskValue.nonzeroBitCount
        // A valid mask is all ones followed by all zeros.
        let expectedMask: UInt32 = prefix == 0 ? 0 : ~UInt32(0) << (32 - prefix)
        guard maskValue == expectedMask else { return nil }
        let network = ip & maskValue
        let octets = (0..<4).map { String((network >> (24 - 8 * $0)) & 0xff) }
        return octets.joined(separator: ".") + "/\(prefix)"
    }

    static func ipv4(_ text: String) -> UInt32? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var value: UInt32 = 0
        for part in parts {
            guard let octet = UInt8(part) else { return nil }
            value = value << 8 | UInt32(octet)
        }
        return value
    }
}
