import Foundation
import WSCore

/// Persists `TrustStore` as JSON. Owner-only permissions; never throws on load.
public struct TrustStoreFile: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `~/Library/Application Support/WifiShield/trust.json` (inside the container when sandboxed).
    public static func standard() -> TrustStoreFile {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return TrustStoreFile(url: base.appendingPathComponent("WifiShield/trust.json"))
    }

    public func load() -> TrustStore {
        guard let data = try? Data(contentsOf: url) else { return TrustStore() }
        if let store = try? JSONDecoder().decode(TrustStore.self, from: data) { return store }
        // Keep the unreadable file for inspection instead of silently overwriting it later.
        let aside = URL(fileURLWithPath: url.path + ".corrupt")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return TrustStore()
    }

    public func save(_ store: TrustStore) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(store).write(to: url, options: [.atomic])
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
