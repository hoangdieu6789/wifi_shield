import SwiftUI

/// First-run onboarding (docs/ui-design.md §3.2). Every step can be skipped.
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @State private var step = 0
    @State private var launchAtLogin = true
    @State private var showInMenuBar = true

    private let stepCount = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ForEach(0..<stepCount, id: \.self) { index in
                    Circle().fill(index <= step ? Color.accentColor : Color.secondary.opacity(0.3)).frame(width: 7, height: 7)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step + 1) of \(stepCount)")
            .padding(.bottom, 22)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack {
                Button("Back") { step -= 1 }.disabled(step == 0)
                Spacer()
                actions
            }
        }
        .padding(EdgeInsets(top: 32, leading: 40, bottom: 24, trailing: 40))
        .frame(width: 520, height: 420)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case 0:
            page("Know when a Wi-Fi network isn't safe",
                 "WifiShield quietly checks the Wi-Fi you join and warns you about fake networks, open networks and redirected traffic.")
            Text("Everything runs on this Mac. WifiShield never sends your network data anywhere and never changes your VPN.")
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                .padding(.top, 14)
        case 1:
            page("Allow Location to read network names",
                 "macOS hides Wi-Fi network names unless an app has Location access. WifiShield uses it only to read network names. Your location is never stored.")
        case 2:
            page("Only important alerts",
                 "WifiShield notifies you only when a network looks dangerous. Safe networks stay silent.")
        default:
            page("You're set",
                 "WifiShield lives in the menu bar. Click the shield to see how your current network looks. If the icon is hidden, open WifiShield from Spotlight to see the Dashboard.")
            Toggle("Launch WifiShield at login", isOn: $launchAtLogin).padding(.top, 12)
            Toggle("Show WifiShield in the menu bar", isOn: $showInMenuBar)
        }
    }

    @ViewBuilder private var actions: some View {
        switch step {
        case 1:
            Button("Not Now") { step += 1 }
            Button("Allow Location…") { app.requestLocationOrOpenSettings(); step += 1 }.keyboardShortcut(.defaultAction)
        case 2:
            Button("Not Now") { step += 1 }
            Button("Allow Notifications…") {
                Task { _ = await app.requestNotifications(); step += 1 }
            }.keyboardShortcut(.defaultAction)
        case 3:
            Button("Done") { app.finishOnboarding(launchAtLogin: launchAtLogin) }.keyboardShortcut(.defaultAction)
        default:
            Button("Continue") { step += 1 }.keyboardShortcut(.defaultAction)
        }
    }

    private func page(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title.weight(.semibold))
            Text(text).font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
