import SwiftUI
import WSAppCore
import WSCore

/// The menu bar menu (docs/ui-design.md §3.1). Renders `MenuModel`; no logic here.
struct MenuContent: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let menu = app.menu

        Button {} label: { Label(menu.header.title, systemImage: menu.menuBarSymbol) }
            .disabled(true)
        Text(menu.header.subtitle)

        if !menu.infoLines.isEmpty {
            Divider()
            ForEach(menu.infoLines, id: \.self) { Text($0) }
        }

        if let extra = menu.extraAction {
            Divider()
            Button(extra.title) { app.perform(extra) }
        }

        if !menu.alertItems.isEmpty {
            Divider()
            ForEach(Array(menu.alertItems.enumerated()), id: \.offset) { _, item in
                Menu {
                    ForEach(item.actions, id: \.title) { action in
                        Button(action.title) { app.perform(action, for: item.alert) }
                    }
                } label: {
                    Label(item.title, systemImage: item.symbol)
                }
            }
            if let more = menu.moreAlertsNote {
                Button(more) { app.showDashboard() }
            }
        }

        Divider()
        Toggle("Trust This Network", isOn: Binding(get: { menu.trust.isOn }, set: { app.setTrusted($0) }))
            .disabled(!menu.trust.isEnabled)
        Button("Check Now") { app.refresh() }
            .keyboardShortcut("r")
            .disabled(!menu.checkNowEnabled)

        Divider()
        Button("Open Dashboard…") { app.showDashboard() }
            .keyboardShortcut("d")
        SettingsLink { Text("Settings…") }
            .keyboardShortcut(",")

        Divider()
        Button("Quit WifiShield") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
