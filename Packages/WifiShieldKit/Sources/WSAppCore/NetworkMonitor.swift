import Foundation
import Observation
import WSCore

// MARK: - Dependencies (real implementations live in platform/probe modules)

/// One read of the OS network state.
public struct SensorReading: Sendable, Equatable {
    /// `connected` is nil when the name is hidden (no Location permission) even if associated.
    public var snapshot: NetworkSnapshot
    /// Wi-Fi is on and associated with some network.
    public var isAssociated: Bool
    /// Security of the associated network (readable without Location).
    public var security: WiFiSecurity
    public var vpn: VPNState

    public init(snapshot: NetworkSnapshot, isAssociated: Bool, security: WiFiSecurity, vpn: VPNState) {
        self.snapshot = snapshot
        self.isAssociated = isAssociated
        self.security = security
        self.vpn = vpn
    }
}

public protocol NetworkSensor: Sendable {
    func read() -> SensorReading
}

public protocol ProbeRunning: Sendable {
    func captive() async -> CaptiveProbeResult
    func dnsCanary() async -> DNSCanaryResult
}

public protocol AlertNotifying: Sendable {
    func notify(_ copy: AlertCopy, alert: Alert) async
}

public protocol TrustPersisting: Sendable {
    func load() -> TrustStore
    func save(_ store: TrustStore) throws
}

extension TrustStoreFile: TrustPersisting {}

public struct KnownNetwork: Sendable, Equatable, Identifiable {
    public var ssid: String
    public var isTrusted: Bool
    public var accessPointCount: Int
    public var id: String { ssid }
}

// MARK: - Monitor

/// Runs one detection pass per `refresh()` and publishes `state` for the UI.
/// Read-only towards the system: it never changes Wi-Fi, VPN or routing.
@MainActor
@Observable
public final class NetworkMonitor {
    public private(set) var state: MonitorState = .initial
    /// When false, no captive/DNS probes are sent (Settings → "Run network probes").
    public var probesEnabled = true

    private let sensor: NetworkSensor
    private let probes: ProbeRunning
    private let notifier: AlertNotifying
    private let storage: TrustPersisting
    private let historyStore: any ValueStoring<AlertLog>
    private let muteStore: any ValueStoring<MuteList>
    private let clock: @Sendable () -> Date

    private var engine: DetectionEngine
    private var throttler = NotificationThrottler()
    private var captive = CaptivePortalStateMachine()
    private var mutes: MuteList
    private var log: AlertLog
    /// Alert kinds already logged for the current network (logged again only after they clear).
    private var loggedKinds: Set<FindingKind> = []

    private var networkKey: String?
    private var lastReading: SensorReading?
    private var previousSnapshot: NetworkSnapshot?
    private var lastCanary: DNSCanaryResult?

    public init(sensor: NetworkSensor, probes: ProbeRunning, notifier: AlertNotifying, storage: TrustPersisting,
                history: any ValueStoring<AlertLog> = InMemoryStore(AlertLog()),
                mutes: any ValueStoring<MuteList> = InMemoryStore(MuteList()),
                clock: @escaping @Sendable () -> Date = { Date() }) {
        self.sensor = sensor
        self.probes = probes
        self.notifier = notifier
        self.storage = storage
        self.historyStore = history
        self.muteStore = mutes
        self.clock = clock
        self.engine = DetectionEngine(trust: storage.load())
        self.mutes = mutes.load()
        var log = history.load()
        log.prune(now: clock())
        self.log = log
    }

    /// Local alert history, newest first (Dashboard → Alerts).
    public var history: [AlertLogEntry] { log.entries }

    public func clearHistory() {
        log = AlertLog(maxEntries: log.maxEntries)
        try? historyStore.save(log)
    }

    public func refresh() async {
        let reading = sensor.read()
        guard reading.isAssociated else {
            state = MonitorState(phase: .notConnected, ssid: nil, security: .unknown, routerIP: nil, vpn: reading.vpn,
                                 alerts: [], isTrusted: false, lastChecked: clock())
            networkKey = nil
            previousSnapshot = nil
            lastReading = nil
            loggedKinds = []
            return
        }

        let key = Self.key(for: reading)
        let changed = key != networkKey
        if changed {
            networkKey = key
            previousSnapshot = nil
            lastCanary = nil
            loggedKinds = []
            captive = CaptivePortalStateMachine()
            captive.handle(.joinedNetwork)
        }
        state = makeState(reading, phase: .checking, alerts: changed ? [] : state.alerts)

        if probesEnabled {
            captive.handle(.probe(await probes.captive()))
            lastCanary = await probes.dnsCanary()
        }

        lastReading = reading
        let alerts = evaluate(reading, previous: previousSnapshot)
        previousSnapshot = reading.snapshot
        state = makeState(reading, phase: .ready, alerts: alerts)
        record(alerts, ssid: reading.snapshot.connected?.ssid)
        await notify(alerts, ssid: reading.snapshot.connected?.ssid)
    }

    // MARK: User actions

    /// Networks WifiShield has learned, sorted by name (Dashboard → Networks).
    public var knownNetworks: [KnownNetwork] {
        engine.trust.fingerprints.values
            .map { KnownNetwork(ssid: $0.ssid, isTrusted: engine.trust.isTrusted($0.ssid), accessPointCount: $0.knownBSSIDs.count) }
            .sorted { $0.ssid.localizedStandardCompare($1.ssid) == .orderedAscending }
    }

    public func setTrusted(_ trusted: Bool, ssid: String) async {
        engine.trust.setTrusted(trusted, ssid: ssid)
        persist()
        reassess()
    }

    public func forget(ssid: String) async {
        engine.trust.forget(ssid: ssid)
        persist()
        reassess()
    }

    public func setTrusted(_ trusted: Bool) async {
        guard let ssid = lastReading?.snapshot.connected?.ssid else { return }
        await setTrusted(trusted, ssid: ssid)
    }

    /// "I Changed My Router": accept the current router as the legitimate one for this network.
    public func acceptRouterChange() async {
        guard let reading = lastReading, reading.snapshot.connected != nil else { return }
        engine.trust.relearn(from: reading.snapshot)
        persist()
        reassess()
    }

    /// "Don't Warn Me on This Network" for one kind of alert.
    public func mute(_ kind: FindingKind) async {
        let ssid = lastReading?.snapshot.connected?.ssid ?? Self.hiddenName
        mutes.mute(kind, ssid: ssid)
        try? muteStore.save(mutes)
        throttler.mute(kind, ssid: ssid)
        reassess()
    }

    // MARK: Internals

    private static let hiddenName = "(hidden)"

    /// Re-run policy on the last reading after a user decision, without new probes.
    /// Never learns: a user decision (e.g. Forget) must not be undone by re-learning immediately.
    private func reassess() {
        guard let reading = lastReading else { return }
        state = makeState(reading, phase: .ready, alerts: evaluate(reading, previous: nil, learn: false))
    }

    private func evaluate(_ reading: SensorReading, previous: NetworkSnapshot?, learn: Bool = true) -> [Alert] {
        let input = DetectionInput(snapshot: reading.snapshot, previous: previous, captive: captive.state,
                                   canary: lastCanary, vpn: reading.vpn)
        var alerts: [Alert]
        if reading.snapshot.connected != nil, learn {
            let before = engine.trust
            alerts = engine.process(input)
            if engine.trust != before { persist() }
        } else {
            // Throwaway copy: nothing is learned. With a hidden name, use a placeholder identity.
            var scratch = engine
            var scratchInput = input
            if scratchInput.snapshot.connected == nil {
                scratchInput.snapshot.connected = ConnectedNetwork(ssid: "", bssid: "", security: reading.security)
            }
            alerts = scratch.process(scratchInput)
        }
        let ssid = reading.snapshot.connected?.ssid ?? Self.hiddenName
        alerts.removeAll { mutes.isMuted($0.kind, ssid: ssid) }
        return alerts
    }

    /// Logs alerts (caution and above) when they first appear on the current network.
    private func record(_ alerts: [Alert], ssid: String?) {
        let active = alerts.filter { $0.severity >= .caution }
        let new = active.filter { !loggedKinds.contains($0.kind) }
        loggedKinds = Set(active.map(\.kind))
        guard !new.isEmpty else { return }
        let now = clock()
        for alert in new { log.record(alert, ssid: ssid, at: now) }
        log.prune(now: now)
        try? historyStore.save(log)
    }

    private func notify(_ alerts: [Alert], ssid: String?) async {
        let now = clock()
        for alert in alerts where throttler.shouldNotify(alert, ssid: ssid ?? Self.hiddenName, now: now) {
            await notifier.notify(AlertCopy.make(for: alert, ssid: ssid), alert: alert)
        }
    }

    private func persist() {
        try? storage.save(engine.trust)
    }

    private func makeState(_ reading: SensorReading, phase: MonitorPhase, alerts: [Alert]) -> MonitorState {
        let ssid = reading.snapshot.connected?.ssid
        return MonitorState(phase: phase, ssid: ssid, security: reading.security, routerIP: reading.snapshot.gateway?.ip,
                            vpn: reading.vpn, alerts: alerts, isTrusted: ssid.map(engine.trust.isTrusted) ?? false,
                            lastChecked: phase == .ready ? clock() : state.lastChecked)
    }

    /// Identity of "the same network": name + access point, or router + subnet when the name is hidden.
    private static func key(for reading: SensorReading) -> String {
        if let network = reading.snapshot.connected { return "\(network.ssid)|\(network.bssid)" }
        return "hidden|\(reading.snapshot.gateway?.ip ?? "-")|\(reading.snapshot.subnet ?? "-")"
    }
}
