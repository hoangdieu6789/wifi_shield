import SwiftUI

/// Settings (docs/ui-design.md §3.5).
struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var confirmForgetAll = false

    var body: some View {
        @Bindable var app = app
        Form {
            Section("General") {
                Toggle("Launch at login", isOn: $app.launchAtLogin)
                Toggle("Run network checks", isOn: $app.probesEnabled)
                Text("Sends one request to captive.apple.com and looks up one random, made-up web address. Nothing about your network is sent.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Privacy") {
                Text("All data stays on this Mac. WifiShield never changes your Wi-Fi or VPN settings.")
                Button("Forget All Networks…") { confirmForgetAll = true }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .confirmationDialog("Forget all networks?", isPresented: $confirmForgetAll) {
            Button("Forget All Networks", role: .destructive) {
                Task { for network in app.monitor.knownNetworks { await app.monitor.forget(ssid: network.ssid) } }
            }
        } message: {
            Text("WifiShield will learn networks again as you join them.")
        }
    }
}
