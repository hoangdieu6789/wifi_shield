import AppKit
import SwiftUI
import WSAppCore

@main
struct WifiShieldApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent().environment(delegate.model)
        } label: {
            let menu = delegate.model.menu
            Image(systemName: menu.menuBarSymbol)
                .accessibilityLabel(menu.accessibilityLabel)
        }
        Settings {
            SettingsView().environment(delegate.model)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor lazy var model = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated { model.start() }
    }

    /// The menu bar icon can be hidden (notch, user choice): launching the app again opens the Dashboard.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { model.showDashboard() }
        return false
    }
}
