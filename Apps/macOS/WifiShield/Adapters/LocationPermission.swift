import CoreLocation

/// Location access is only used so macOS reveals Wi-Fi names (SSID/BSSID). We never request a location fix.
@MainActor
final class LocationPermission: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var onChange: (@MainActor () -> Void)?

    override init() {
        super.init()
        manager.delegate = self
    }

    var isGranted: Bool {
        // macOS reports .authorizedAlways when granted; raw 4 is "when in use" on newer systems.
        let status = manager.authorizationStatus
        return status == .authorizedAlways || status.rawValue == 4
    }

    var isUndetermined: Bool { manager.authorizationStatus == .notDetermined }

    func request() {
        manager.requestWhenInUseAuthorization()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.onChange?() }
    }
}
