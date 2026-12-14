import Foundation
import WSCore

/// One remembered alert, stored as user-facing text (no raw technical model).
public struct AlertLogEntry: Sendable, Equatable, Codable, Identifiable {
    public var id: UUID
    public var date: Date
    public var ssid: String?
    public var kind: FindingKind
    public var severity: Severity
    public var title: String
    public var evidence: [String]
}

/// Local alert history: newest first, 30-day retention, bounded size. Never leaves the Mac.
public struct AlertLog: Sendable, Equatable, Codable {
    public static let retention: TimeInterval = 30 * 86_400

    public private(set) var entries: [AlertLogEntry] = []
    public var maxEntries: Int

    public init(maxEntries: Int = 1000) {
        self.maxEntries = maxEntries
    }

    public mutating func record(_ alert: Alert, ssid: String?, at date: Date) {
        let entry = AlertLogEntry(
            id: UUID(), date: date, ssid: ssid, kind: alert.kind, severity: alert.severity,
            title: AlertCopy.make(for: alert, ssid: ssid).title,
            evidence: alert.evidence.map(EvidenceText.describe))
        entries.insert(entry, at: 0)
        if entries.count > maxEntries { entries.removeLast(entries.count - maxEntries) }
    }

    public mutating func prune(now: Date) {
        entries.removeAll { now.timeIntervalSince($0.date) > Self.retention }
    }
}

/// "Don't Warn Me on This Network" choices, per network and alert kind.
public struct MuteList: Sendable, Equatable, Codable {
    private var muted: [String: Set<FindingKind>] = [:]

    public init() {}

    public func isMuted(_ kind: FindingKind, ssid: String) -> Bool {
        muted[ssid]?.contains(kind) ?? false
    }

    public mutating func mute(_ kind: FindingKind, ssid: String) {
        muted[ssid, default: []].insert(kind)
    }

    public mutating func unmute(_ kind: FindingKind, ssid: String) {
        muted[ssid]?.remove(kind)
        if muted[ssid]?.isEmpty == true { muted[ssid] = nil }
    }
}
