import Foundation
import WSCore

/// Interprets a getaddrinfo outcome for the DNS canary.
public enum DNSCanaryLookup {
    public static func result(gaiError: Int32, addresses: [String]) -> DNSCanaryResult {
        switch gaiError {
        case 0: addresses.isEmpty ? .nxdomain : .resolved(addresses)
        case EAI_NONAME: .nxdomain
        default: .failed
        }
    }
}

/// Resolves a random non-existent hostname through the system resolver (so it follows
/// whatever DNS the network or a VPN configured; we never pick a resolver ourselves).
public struct DNSCanaryProbe: Sendable {
    public init() {}

    public func run(hostname: String = DNSCanary.makeHostname()) async -> DNSCanaryResult {
        await Task.detached(priority: .utility) {
            var hints = addrinfo()
            hints.ai_family = AF_UNSPEC
            hints.ai_socktype = SOCK_STREAM
            var list: UnsafeMutablePointer<addrinfo>?
            let code = getaddrinfo(hostname, nil, &hints, &list)
            defer { if let list { freeaddrinfo(list) } }

            var addresses: [String] = []
            var cursor = list
            while let info = cursor {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(info.pointee.ai_addr, info.pointee.ai_addrlen, &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let bytes = host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                    let address = String(decoding: bytes, as: UTF8.self)
                    if !addresses.contains(address) { addresses.append(address) }
                }
                cursor = info.pointee.ai_next
            }
            return DNSCanaryLookup.result(gaiError: code, addresses: addresses)
        }.value
    }
}
