/// Flags networks without encryption or with broken encryption (WEP).
public struct OpenNetworkDetector: Sendable {
    public init() {}

    public func evaluate(_ snapshot: NetworkSnapshot) -> [Finding] {
        guard let network = snapshot.connected else { return [] }
        switch network.security {
        case .open: return [Finding(kind: .openNetwork)]
        case .wep: return [Finding(kind: .weakEncryption)]
        default: return []
        }
    }
}
