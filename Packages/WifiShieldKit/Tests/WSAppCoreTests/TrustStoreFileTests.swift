import Foundation
import Testing
import WSCore
@testable import WSAppCore

@Suite struct TrustStoreFileTests {
    let dir: URL

    init() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ws-trust-\(UUID().uuidString)")
    }

    func sampleStore() -> TrustStore {
        var store = TrustStore()
        store.learn(from: NetworkSnapshot(
            connected: ConnectedNetwork(ssid: "HomeNet", bssid: "aa:bb:cc:00:00:01", security: .wpa2Personal),
            gateway: GatewayInfo(ip: "192.168.1.1"), subnet: "192.168.1.0/24", dnsServers: ["192.168.1.1"]))
        store.setTrusted(true, ssid: "HomeNet")
        return store
    }

    @Test func missingFileLoadsEmptyStore() {
        let file = TrustStoreFile(url: dir.appendingPathComponent("trust.json"))
        #expect(file.load() == TrustStore())
    }

    @Test func saveThenLoadRoundTrips() throws {
        let file = TrustStoreFile(url: dir.appendingPathComponent("trust.json"))
        try file.save(sampleStore())
        #expect(file.load() == sampleStore())
    }

    @Test func saveCreatesMissingDirectories() throws {
        let file = TrustStoreFile(url: dir.appendingPathComponent("a/b/trust.json"))
        try file.save(sampleStore())
        #expect(FileManager.default.fileExists(atPath: file.url.path))
    }

    /// Network names are private: only the owner may read the file.
    @Test func savedFileIsOwnerOnly() throws {
        let file = TrustStoreFile(url: dir.appendingPathComponent("trust.json"))
        try file.save(sampleStore())
        let permissions = try FileManager.default.attributesOfItem(atPath: file.url.path)[.posixPermissions] as? Int
        #expect(permissions == 0o600)
    }

    /// A corrupt file must not crash the app or block monitoring; it is kept aside for inspection.
    @Test func corruptFileLoadsEmptyAndIsMovedAside() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("trust.json")
        try Data("{not json".utf8).write(to: url)
        let file = TrustStoreFile(url: url)
        #expect(file.load() == TrustStore())
        #expect(FileManager.default.fileExists(atPath: url.path + ".corrupt"))
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
