import AppKit
import CoreWLAN
import SystemConfiguration

/// Listens for OS events that mean "the network may have changed" and calls `onEvent`.
/// Sources: CoreWLAN (SSID/BSSID/link/power), SCDynamicStore (route + DNS), wake from sleep,
/// and a slow fallback timer. Passive: never scans and never changes anything.
@MainActor
final class NetworkEventMonitor: NSObject {
    var onEvent: (@MainActor () -> Void)?

    private let wifi = CWWiFiClient.shared()
    private var store: SCDynamicStore?
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?

    func start() {
        wifi.delegate = self
        for event in [CWEventType.ssidDidChange, .bssidDidChange, .linkDidChange, .powerDidChange] {
            try? wifi.startMonitoringEvent(with: event)
        }
        startDynamicStore()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?() }
        }
        // Fallback: re-check every 5 minutes; generous tolerance lets macOS coalesce wakeups.
        let timer = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?() }
        }
        timer.tolerance = 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func startDynamicStore() {
        var context = SCDynamicStoreContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                            retain: nil, release: nil, copyDescription: nil)
        let callback: SCDynamicStoreCallBack = { _, _, info in
            guard let info else { return }
            let monitor = Unmanaged<NetworkEventMonitor>.fromOpaque(info).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.onEvent?() }
        }
        guard let store = SCDynamicStoreCreate(nil, "WifiShield.events" as CFString, callback, &context) else { return }
        let keys = ["State:/Network/Global/IPv4", "State:/Network/Global/DNS"] as CFArray
        SCDynamicStoreSetNotificationKeys(store, keys, nil)
        SCDynamicStoreSetDispatchQueue(store, .main)
        self.store = store
    }
}

extension NetworkEventMonitor: CWEventDelegate {
    nonisolated func ssidDidChangeForWiFiInterface(withName interfaceName: String) { forward() }
    nonisolated func bssidDidChangeForWiFiInterface(withName interfaceName: String) { forward() }
    nonisolated func linkDidChangeForWiFiInterface(withName interfaceName: String) { forward() }
    nonisolated func powerStateDidChangeForWiFiInterface(withName interfaceName: String) { forward() }

    nonisolated private func forward() {
        Task { @MainActor in self.onEvent?() }
    }
}
