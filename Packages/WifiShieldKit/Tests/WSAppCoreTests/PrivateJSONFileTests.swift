import Foundation
import Testing
import WSCore
@testable import WSAppCore

@Suite struct PrivateJSONFileTests {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ws-json-\(UUID().uuidString)")

    @Test func missingFileGivesEmptyValue() {
        let file = PrivateJSONFile(url: dir.appendingPathComponent("log.json"), empty: AlertLog())
        #expect(file.load() == AlertLog())
    }

    @Test func roundTripsAnyCodableValue() throws {
        let file = PrivateJSONFile(url: dir.appendingPathComponent("mutes.json"), empty: MuteList())
        var mutes = MuteList()
        mutes.mute(.openNetwork, ssid: "Cafe")
        try file.save(mutes)
        #expect(file.load() == mutes)
        let permissions = try FileManager.default.attributesOfItem(atPath: file.url.path)[.posixPermissions] as? Int
        #expect(permissions == 0o600)
    }

    @Test func corruptFileGivesEmptyValueAndIsMovedAside() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("log.json")
        try Data("garbage".utf8).write(to: url)
        #expect(PrivateJSONFile(url: url, empty: AlertLog()).load() == AlertLog())
        #expect(FileManager.default.fileExists(atPath: url.path + ".corrupt"))
    }
}
