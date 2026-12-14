import SwiftUI
import WSAppCore
import WSCore

/// Dashboard window (docs/ui-design.md §3.4): This Network, Alerts, Networks.
struct DashboardView: View {
    enum Section: String, CaseIterable, Identifiable {
        case network = "This Network"
        case alerts = "Alerts"
        case networks = "Networks"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .network: "wifi"
            case .alerts: "bell"
            case .networks: "list.bullet"
            }
        }
    }

    @State private var section: Section? = .network

    var body: some View {
        NavigationSplitView {
            List(Section.allCases, selection: $section) { item in
                Label(item.rawValue, systemImage: item.symbol).tag(item)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
        } detail: {
            switch section ?? .network {
            case .network: ThisNetworkView()
            case .alerts: AlertHistoryView()
            case .networks: NetworksView()
            }
        }
        .frame(minWidth: 720, minHeight: 480)
    }
}

private struct AlertHistoryView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let entries = app.monitor.history
        Group {
            if entries.isEmpty {
                ContentUnavailableView("No Alerts", systemImage: "checkmark.shield",
                                       description: Text("Warnings from the last 30 days will appear here."))
            } else {
                List(entries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Label {
                                Text(entry.title).font(.body.weight(.semibold))
                            } icon: {
                                Image(systemName: entry.severity == .danger ? "xmark.shield.fill" : "exclamationmark.shield")
                                    .foregroundStyle(color(for: entry.severity))
                            }
                            Spacer()
                            Text(entry.date, format: .dateTime.day().month().hour().minute())
                                .foregroundStyle(.secondary).monospacedDigit()
                        }
                        ForEach(entry.evidence, id: \.self) { line in
                            Text(line).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle("Alerts")
        .navigationSubtitle("Last 30 days · stored only on this Mac")
    }
}

private struct ThisNetworkView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let menu = app.menu
        let state = app.monitor.state
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: menu.menuBarSymbol)
                        .font(.title2)
                        .foregroundStyle(color(for: menu.status))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.ssid ?? "Name Hidden").font(.title2.weight(.semibold))
                        Text("\(menu.header.title) · \(menu.header.subtitle)").foregroundStyle(.secondary)
                    }
                }

                if menu.status == .limited {
                    GroupBox {
                        HStack {
                            Text("macOS hides network names until WifiShield has Location access, so fake network checks are off.")
                            Spacer()
                            Button("Allow Location Access…") { app.perform(.allowLocationAccess) }
                        }
                    }
                }

                if !state.alerts.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Alerts").font(.headline)
                        ForEach(Array(state.alerts.enumerated()), id: \.offset) { _, alert in
                            AlertRow(alert: alert, ssid: state.ssid)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Details").font(.headline)
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                        row("Security", MenuModel.securityLabel(state.security))
                        row("Router", state.routerIP ?? "—", mono: true)
                        row("VPN", vpnText(state.vpn))
                        row("Trusted", state.isTrusted ? "Yes" : "No")
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("This Network")
    }

    @ViewBuilder private func row(_ label: String, _ value: String, mono: Bool = false) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).font(mono ? .system(.body, design: .monospaced) : .body).textSelection(.enabled)
        }
    }

    private func vpnText(_ vpn: VPNState) -> String {
        switch vpn {
        case .inactive: "Off"
        case .fullTunnel(let interface): "On — all traffic (\(interface))"
        case .splitTunnel(let interface): "On — some traffic (\(interface))"
        }
    }
}

private struct AlertRow: View {
    @Environment(AppModel.self) private var app
    let alert: WSCore.Alert
    let ssid: String?

    var body: some View {
        let copy = AlertCopy.make(for: alert, ssid: ssid)
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Label {
                    Text(copy.title).font(.body.weight(.semibold))
                } icon: {
                    Image(systemName: alert.severity == .danger ? "xmark.shield.fill" : "exclamationmark.shield")
                        .foregroundStyle(color(for: alert.severity))
                }
                Text(copy.body)
                ForEach(Array(alert.evidence.enumerated()), id: \.offset) { _, evidence in
                    Text(EvidenceText.describe(evidence)).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }
                HStack {
                    ForEach(MenuModel.actions(for: alert).filter { $0 != .showDetails }, id: \.title) { action in
                        Button(action.title.replacingOccurrences(of: "…", with: "")) { app.perform(action, for: alert) }
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct NetworksView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let networks = app.monitor.knownNetworks
        Group {
            if networks.isEmpty {
                ContentUnavailableView("No Networks Yet", systemImage: "wifi",
                                       description: Text("Networks you join will appear here."))
            } else {
                Table(networks) {
                    TableColumn("Name", value: \.ssid)
                    TableColumn("Trusted") { network in
                        Toggle("Trusted", isOn: Binding(
                            get: { network.isTrusted },
                            set: { value in Task { await app.monitor.setTrusted(value, ssid: network.ssid) } }))
                            .labelsHidden()
                    }
                    .width(70)
                    TableColumn("Access Points") { Text("\($0.accessPointCount)") }.width(100)
                    TableColumn("") { network in
                        Button("Forget") { Task { await app.monitor.forget(ssid: network.ssid) } }
                    }
                    .width(80)
                }
            }
        }
        .navigationTitle("Networks")
    }
}

func color(for status: DisplayStatus) -> Color {
    switch status {
    case .safe: .green
    case .caution: .orange
    case .danger: .red
    case .limited, .checking, .off: .secondary
    }
}

func color(for severity: Severity) -> Color {
    switch severity {
    case .danger: .red
    case .caution: .orange
    case .info, .safe: .secondary
    }
}
