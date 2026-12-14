import Foundation
import WSCore
import WSMacOS
import WSProbes

// Developer tool: one read-only detection pass on this Mac. Prints only to the local terminal.

let provider = MacSnapshotProvider()
let radio = provider.radio()
let snapshot = provider.snapshot()
let vpn = provider.vpnState()

print("Wi-Fi interface : \(radio.interfaceName ?? "none") power=\(radio.powerOn)")
print("Security        : \(radio.security.rawValue)  RSSI \(radio.rssi) dBm  channel \(radio.channel.map(String.init) ?? "-")")
print("SSID/BSSID      : \(radio.identityAvailable ? "available" : "hidden by macOS (Location permission needed)")")
print("Scan cache      : \(radio.scanCacheCount) networks, \(snapshot.nearby.filter { $0.ssid != nil }.count) with SSID")
print("Gateway         : \(snapshot.gateway?.ip ?? "-")  subnet \(snapshot.subnet ?? "-")")
print("DNS             : \(snapshot.dnsServers.joined(separator: ", "))")
print("VPN             : \(vpn)")

var captive = CaptivePortalStateMachine()
captive.handle(.joinedNetwork)
let captiveResult = await CaptiveProbe().run()
captive.handle(.probe(captiveResult))
print("Captive probe   : \(captiveResult) → state \(captive.state.rawValue)")

let canary = await DNSCanaryProbe().run()
print("DNS canary      : \(canary)")

// Without Location permission there is no SSID, so evaluate with a placeholder identity.
// The placeholder is never learned or persisted.
var evaluated = snapshot
if evaluated.connected == nil, radio.interfaceName != nil, radio.channel != nil {
    evaluated.connected = ConnectedNetwork(ssid: "(hidden)", bssid: "(hidden)", security: radio.security)
}
var engine = DetectionEngine()
let alerts = engine.process(DetectionInput(snapshot: evaluated, previous: nil, captive: captive.state, canary: canary, vpn: vpn))
print("Overall         : \(AlertPolicy.overall(alerts))")
for alert in alerts {
    print("  [\(alert.severity)] \(alert.kind.rawValue) → advice: \(alert.advice.rawValue)  \(alert.evidence)")
}
