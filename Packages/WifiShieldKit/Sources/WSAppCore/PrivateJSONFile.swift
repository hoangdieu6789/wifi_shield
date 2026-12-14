import Foundation
import WSCore

/// Loads and saves one value. Implementations must never throw or crash on load.
public protocol ValueStoring<Value>: Sendable {
    associatedtype Value
    func load() -> Value
    func save(_ value: Value) throws
}

/// A JSON file readable only by the owner (0600, directory 0700), written atomically.
/// Missing file → `empty`; unreadable file → moved aside as `.corrupt`, then `empty`.
public struct PrivateJSONFile<Value: Codable & Sendable>: ValueStoring {
    public let url: URL
    private let empty: Value

    public init(url: URL, empty: Value) {
        self.url = url
        self.empty = empty
    }

    public func load() -> Value {
        guard let data = try? Data(contentsOf: url) else { return empty }
        if let value = try? JSONDecoder().decode(Value.self, from: data) { return value }
        let aside = URL(fileURLWithPath: url.path + ".corrupt")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return empty
    }

    public func save(_ value: Value) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: url, options: [.atomic])
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    /// `~/Library/Application Support/WifiShield/<name>` (inside the container when sandboxed).
    public static func standard(_ name: String, empty: Value) -> PrivateJSONFile<Value> {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return PrivateJSONFile(url: base.appendingPathComponent("WifiShield/\(name)"), empty: empty)
    }
}

/// In-memory store, the default for tests and previews.
public final class InMemoryStore<Value: Sendable>: ValueStoring, @unchecked Sendable {
    public private(set) var value: Value
    public private(set) var saves = 0

    public init(_ value: Value) {
        self.value = value
    }

    public func load() -> Value { value }

    public func save(_ value: Value) throws {
        self.value = value
        saves += 1
    }
}
