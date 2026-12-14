import Foundation

/// Decides whether an alert deserves a system notification. Only `.danger` notifies,
/// at most once per (network, kind) per cooldown window, and never for muted pairs.
public struct NotificationThrottler: Sendable {
    private struct Key: Hashable, Sendable {
        var ssid: String
        var kind: FindingKind
    }

    public var cooldown: TimeInterval
    private var lastNotified: [Key: Date] = [:]
    private var muted: Set<Key> = []

    public init(cooldown: TimeInterval = 30 * 60) {
        self.cooldown = cooldown
    }

    public mutating func mute(_ kind: FindingKind, ssid: String) {
        muted.insert(Key(ssid: ssid, kind: kind))
    }

    public mutating func shouldNotify(_ alert: Alert, ssid: String, now: Date) -> Bool {
        guard alert.severity == .danger else { return false }
        let key = Key(ssid: ssid, kind: alert.kind)
        guard !muted.contains(key) else { return false }
        if let last = lastNotified[key], now.timeIntervalSince(last) < cooldown { return false }
        lastNotified[key] = now
        return true
    }
}
