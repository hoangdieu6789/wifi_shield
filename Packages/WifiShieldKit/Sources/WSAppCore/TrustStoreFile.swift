import Foundation
import WSCore

/// Persists `TrustStore` as owner-only JSON (see `PrivateJSONFile`).
public struct TrustStoreFile: Sendable {
    private let file: PrivateJSONFile<TrustStore>
    public var url: URL { file.url }

    public init(url: URL) {
        file = PrivateJSONFile(url: url, empty: TrustStore())
    }

    /// `~/Library/Application Support/WifiShield/trust.json` (inside the container when sandboxed).
    public static func standard() -> TrustStoreFile {
        TrustStoreFile(url: PrivateJSONFile.standard("trust.json", empty: TrustStore()).url)
    }

    public func load() -> TrustStore { file.load() }

    public func save(_ store: TrustStore) throws { try file.save(store) }
}
