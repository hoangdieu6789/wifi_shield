import Foundation
import UserNotifications
import WSAppCore
import WSCore

/// Sends danger alerts as system notifications. Actions only open settings or update WifiShield data.
final class UserNotifier: NSObject, AlertNotifying, UNUserNotificationCenterDelegate, @unchecked Sendable {
    enum Action: String {
        case openWiFiSettings = "open-wifi"
        case changedRouter = "changed-router"
        case details = "details"
    }

    static let category = "danger-alert"

    /// Called on the main actor when the user picks an action (or clicks the notification).
    var onAction: (@MainActor (Action) -> Void)?

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let actions = [
            UNNotificationAction(identifier: Action.openWiFiSettings.rawValue, title: "Open Wi-Fi Settings"),
            UNNotificationAction(identifier: Action.changedRouter.rawValue, title: "I Changed My Router"),
        ]
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: actions, intentIdentifiers: [])])
    }

    func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func notify(_ copy: AlertCopy, alert: Alert) async {
        let content = UNMutableNotificationContent()
        content.title = copy.title
        content.body = copy.body
        content.categoryIdentifier = Self.category
        content.interruptionLevel = .timeSensitive
        // One notification per alert kind; a newer one replaces the older.
        let request = UNNotificationRequest(identifier: "alert-\(alert.kind.rawValue)", content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    // Show banners even while WifiShield is the active app.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = Action(rawValue: response.actionIdentifier) ?? .details
        await MainActor.run { onAction?(action) }
    }
}
