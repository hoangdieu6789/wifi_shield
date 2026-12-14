import AppKit
import Observation
import ServiceManagement
import SwiftUI
import WSAppCore
import WSCore

/// Composition root: wires the live adapters to `NetworkMonitor` and handles user actions.
@MainActor
@Observable
final class AppModel {
    let monitor: NetworkMonitor
    let trustFile = TrustStoreFile.standard()

    @ObservationIgnored private let notifier = UserNotifier()
    @ObservationIgnored private let location = LocationPermission()
    @ObservationIgnored private let events = NetworkEventMonitor()
    @ObservationIgnored private lazy var debouncer = Debouncer(delay: .milliseconds(1500)) { [weak self] in
        self?.refresh()
    }
    @ObservationIgnored private let windows = WindowPresenter()
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    private(set) var locationGranted = false

    var menu: MenuModel { MenuModel.make(monitor.state, now: Date()) }

    init() {
        monitor = NetworkMonitor(sensor: MacNetworkSensor(), probes: LiveProbes(), notifier: notifier, storage: trustFile,
                                 history: PrivateJSONFile.standard("alerts.json", empty: AlertLog()),
                                 mutes: PrivateJSONFile.standard("mutes.json", empty: MuteList()))
        monitor.probesEnabled = UserDefaults.standard.object(forKey: Keys.probes) as? Bool ?? true
    }

    func start() {
        notifier.configure()
        notifier.onAction = { [weak self] action in self?.handleNotification(action) }
        location.onChange = { [weak self] in
            self?.locationGranted = self?.location.isGranted ?? false
            self?.debouncer.trigger()
        }
        locationGranted = location.isGranted
        events.onEvent = { [weak self] in self?.debouncer.trigger() }
        events.start()
        refresh()
        if !UserDefaults.standard.bool(forKey: Keys.onboarded) { showOnboarding() }
    }

    func refresh() {
        refreshTask?.cancel()
        refreshTask = Task { await monitor.refresh() }
    }

    // MARK: Menu actions

    func perform(_ action: MenuAction, for alert: WSCore.Alert? = nil) {
        switch action {
        case .openWiFiSettings: open("x-apple.systempreferences:com.apple.wifi-settings-extension")
        case .openVPNSettings: open("x-apple.systempreferences:com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension")
        case .iChangedMyRouter: Task { await monitor.acceptRouterChange() }
        case .showDetails: showDashboard()
        case .muteOnThisNetwork: if let alert { Task { await monitor.mute(alert.kind) } }
        case .allowLocationAccess: requestLocationOrOpenSettings()
        }
    }

    func setTrusted(_ trusted: Bool) {
        Task { await monitor.setTrusted(trusted) }
    }

    func requestLocationOrOpenSettings() {
        if location.isUndetermined {
            NSApp.activate()
            location.request()
        } else {
            open("x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
        }
    }

    func requestNotifications() async -> Bool { await notifier.requestAuthorization() }

    // MARK: Settings

    var probesEnabled: Bool {
        get { monitor.probesEnabled }
        set {
            monitor.probesEnabled = newValue
            UserDefaults.standard.set(newValue, forKey: Keys.probes)
        }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { try? newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
    }

    func finishOnboarding(launchAtLogin: Bool) {
        UserDefaults.standard.set(true, forKey: Keys.onboarded)
        self.launchAtLogin = launchAtLogin
        windows.close(.onboarding)
        refresh()
    }

    // MARK: Windows

    func showDashboard() {
        windows.show(.dashboard, title: "WifiShield", size: NSSize(width: 760, height: 520)) {
            DashboardView().environment(self)
        }
    }

    func showOnboarding() {
        windows.show(.onboarding, title: "Welcome to WifiShield", size: NSSize(width: 520, height: 420)) {
            OnboardingView().environment(self)
        }
    }

    // MARK: Private

    private func handleNotification(_ action: UserNotifier.Action) {
        switch action {
        case .openWiFiSettings: perform(.openWiFiSettings)
        case .changedRouter: perform(.iChangedMyRouter)
        case .details: showDashboard()
        }
    }

    private func open(_ url: String) {
        if let url = URL(string: url) { NSWorkspace.shared.open(url) }
    }

    private enum Keys {
        static let probes = "runNetworkProbes"
        static let onboarded = "didFinishOnboarding"
    }
}

/// AppKit windows for an agent (menu bar) app, so they can be opened from anywhere,
/// including notification actions and relaunch from Spotlight.
@MainActor
final class WindowPresenter {
    enum Kind: String { case dashboard, onboarding }
    private var windows: [Kind: NSWindow] = [:]

    func show<Content: View>(_ kind: Kind, title: String, size: NSSize, @ViewBuilder content: () -> Content) {
        let window = windows[kind] ?? {
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = title
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: content())
            window.setContentSize(size)
            window.center()
            windows[kind] = window
            return window
        }()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func close(_ kind: Kind) {
        windows[kind]?.close()
    }
}
