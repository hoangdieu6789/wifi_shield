import Foundation
import WSAppCore
import WSCore
import WSMacOS
import WSProbes

/// Live `NetworkSensor`: CoreWLAN + SCDynamicStore via `MacSnapshotProvider`. Read-only.
struct MacNetworkSensor: NetworkSensor {
    func read() -> SensorReading {
        let provider = MacSnapshotProvider()
        let radio = provider.radio()
        return SensorReading(
            snapshot: provider.snapshot(),
            isAssociated: radio.powerOn && radio.channel != nil,
            security: radio.security,
            vpn: provider.vpnState()
        )
    }
}

/// Live probes: one captive-portal request and one DNS lookup of a random name.
struct LiveProbes: ProbeRunning {
    func captive() async -> CaptiveProbeResult { await CaptiveProbe().run() }
    func dnsCanary() async -> DNSCanaryResult { await DNSCanaryProbe().run() }
}
