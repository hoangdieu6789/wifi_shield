# WifiShield — Architecture & MVP Plan

Status: draft v0.1 (design only, no code yet)
Scope: Phase 1 macOS, Phase 2 iOS/iPadOS

Items marked **[verify]** are API assumptions that must be confirmed in the M0 spike
(section 6) on the minimum supported macOS and the latest macOS before we build on them.

---

## 0. Design principles

1. **Observe, never intercept.** No proxy, no packet filter in the data path, no
   Network Extension provider, no route-table writes. Detection reads OS state
   (Wi-Fi scan cache, routing/ARP tables, DNS config) and runs a few small,
   rate-limited probes. This guarantees zero throughput/latency cost and zero VPN conflict.
2. **Event-driven, not polling.** Work happens on OS change events (SSID/BSSID/link/route/DNS
   change). Timers exist only as low-frequency fallbacks with large leeway.
3. **Evidence over single signals.** Each detector emits a *finding* with a confidence and
   evidence. Alerts come from a policy layer that combines findings with context
   (trust, captive-portal state, VPN state). No single weak signal raises an alert.
4. **On-device only.** No analytics, no crash reporter that uploads network data, no cloud
   threat feed. The only outbound traffic WifiShield makes is the probes in §3.4 (and an
   optional update check), and they carry no SSID/BSSID/LAN data.
5. **Pure core, thin adapters.** All heuristics are pure Swift over value types, so they are
   unit-testable with recorded snapshots and reusable on iOS.

---

## 1. High-level system architecture

```
┌──────────────────────────────────────────────────────────────────────────┐
│                         Apps (platform UI layer)                         │
│  WifiShield-macOS: MenuBarExtra + Dashboard window + Settings (SwiftUI)  │
│  WifiShield-iOS (Phase 2): App + Widget + Live Activity/Notifications    │
└───────────────▲──────────────────────────────────────────────────────────┘
                │ observes AppState (Observation framework)
┌───────────────┴──────────────────────────────────────────────────────────┐
│                 WifiShieldKit (shared Swift Package)                     │
│                                                                          │
│  WSModels      NetworkSnapshot, AccessPoint, GatewayInfo, DNSConfig,     │
│                VPNState, ExposureReport, Finding, Alert, Severity        │
│  WSSensors     Sensor protocols only (no OS imports):                    │
│                WiFiSensor, RouteSensor, NeighborSensor (ARP),            │
│                DNSSensor, VPNStatusSensor, ExposureSensor                 │
│  WSDetection   Pure detectors: OpenNetwork, SecurityDowngrade/EvilTwin,  │
│                GatewayChange, ARPSpoof, DNSHijack, TLSInterception,      │
│                CaptivePortalStateMachine, LocalExposure                  │
│  WSTrust       Trusted networks, learned fingerprints, re-learn flow     │
│  WSPolicy      Scoring, context (trust/captive/VPN), dedupe, cooldown    │
│  WSProbes      Cross-platform active probes (URLSession/Network.fw):     │
│                captive check, NXDOMAIN canary, TLS chain check           │
│  WSStore       Persistence protocol + SQLite/SwiftData impl, retention   │
│  WSEngine      Orchestrator: events → snapshot → detectors → policy      │
└───────────────▲───────────────────────────────▲──────────────────────────┘
                │ implements sensor protocols   │
┌───────────────┴──────────────┐  ┌─────────────┴───────────────────────────┐
│ WifiShieldMacAdapters        │  │ WifiShieldiOSAdapters (Phase 2)         │
│  CoreWLAN (CWWiFiClient,     │  │  NEHotspotNetwork.fetchCurrent()        │
│   CWEventDelegate, cache)    │  │  NWPathMonitor                          │
│  SCDynamicStore (route, DNS, │  │  (no ARP, no scan, no port info)        │
│   interfaces, VPN state)     │  └─────────────────────────────────────────┘
│  sysctl NET_RT_FLAGS (ARP)   │
│  NWPathMonitor               │
│  Exposure: sharing services, │
│   firewall state, self-probe │
└───────────────▲──────────────┘
                │ XPC (optional, v0.3+, Developer ID build only)
┌───────────────┴──────────────────────────────────────────────────────────┐
│ WifiShieldHelper (privileged LaunchDaemon via SMAppService, opt-in)      │
│  Read-only BPF capture: ARP + inbound SYN/ICMP only, small filter,       │
│  summaries over XPC, never stores or forwards payloads.                  │
└──────────────────────────────────────────────────────────────────────────┘
```

### 1.1 Package layout

```
wifi_shield/
  Packages/WifiShieldKit/          # SPM, platforms: macOS 14, iOS 17
    Sources/WSModels  WSSensors  WSDetection  WSTrust  WSPolicy
            WSProbes  WSStore  WSEngine
    Tests/  (snapshot fixtures: home mesh, hotel portal, evil twin, ARP spoof…)
  Packages/WifiShieldMacAdapters/  # macOS-only, imports CoreWLAN/SystemConfiguration
  Packages/WifiShieldiOSAdapters/  # Phase 2
  Apps/macOS/                      # SwiftUI app target
  Apps/macOS-Helper/               # v0.3+, optional
  Apps/iOS/                        # Phase 2
```

Rules: `WSDetection`, `WSTrust`, `WSPolicy` import only Foundation and `WSModels`. OS frameworks
appear only in adapters (and `WSProbes`, which uses portable Network.framework/URLSession).

### 1.2 Runtime pipeline

```
OS events ──► EventBus (debounce 1–2 s) ──► SnapshotCollector (asks sensors)
          ──► NetworkSnapshot ──► Detectors (parallel, pure) ──► [Finding]
          ──► Policy(trust, captiveState, vpnState, history) ──► [Alert]
          ──► Notifier (UserNotifications) + AppState (menu bar icon) + Store (local log)
```

Triggers: `CWEventDelegate` (`ssidDidChange`, `bssidDidChange`, `linkDidChange`,
`scanCacheUpdated`), `SCDynamicStore` keys (`State:/Network/Global/IPv4`,
`State:/Network/Global/DNS`, `State:/Network/Interface/.*/IPv4`), `NWPathMonitor`, and
wake from sleep. Fallback timer: ARP check every 60 s on untrusted networks only
(5 min on trusted), with `leeway` ≥ 10 s so the OS can coalesce wakeups.

---

## 2. macOS distribution recommendation

| Capability                                   | Mac App Store (Sandbox)                 | Developer ID + notarized DMG      |
|----------------------------------------------|-----------------------------------------|-----------------------------------|
| CoreWLAN current network + cached scan       | Yes (needs Location permission for SSID/BSSID) | Yes (same Location requirement; confirmed §7) |
| NWPathMonitor / SCDynamicStore (read)        | Yes                                     | Yes                               |
| ARP/neighbor table (MACs)                    | **No** (masked without root, see §7)    | Only via privileged helper        |
| Gateway, DNS servers, VPN interface state    | Yes                                     | Yes                               |
| Captive / DNS / TLS probes                   | Yes (`network.client`)                  | Yes                               |
| Read firewall state, sharing services        | Limited (no `socketfilterfw`, no `launchctl`) | Yes                         |
| Passive packet capture (BPF): ARP sniffing, inbound scan detection | **No**            | Yes, via privileged helper (SMAppService daemon) |
| Privileged helper / LaunchDaemon             | **No**                                  | Yes (user approves in Login Items)|
| Updates                                      | App Store                               | Sparkle (appcast; only contacts update host) |
| Trust / discoverability                      | Higher                                  | Needs website, notarization       |

Note: since macOS 15, apps that talk to LAN hosts trigger the Local Network privacy prompt;
we need `NSLocalNetworkUsageDescription` in both channels. Location permission is required in
both channels to read SSID/BSSID; the onboarding must explain why.

**Recommendation: Direct distribution (Developer ID, hardened runtime, notarized DMG) as the
primary channel.** Reasons:

- The highest-value macOS-only detections (passive ARP spoof sniffing, inbound LAN scan
  detection, full exposure audit) need BPF or root-only reads, which the sandbox forbids.
- WifiShield is a security tool; users expect deeper visibility than a sandboxed app can give.

Keep the option for a **Mac App Store "Lite"** later: because all privileged parts live in the
optional helper and an exposure adapter, the same codebase can build a sandboxed target with
those features compiled out (build flag `WS_SANDBOX`). The MVP itself does not need the
helper, so we design the MVP to run inside the sandbox entitlements set too — this keeps the
MAS door open at no extra cost.

---

## 3. Passive detection & false-positive strategy

### 3.1 Network fingerprint (the key to low false positives)

For each network the user connects to, WifiShield learns a fingerprint locally:

```
NetworkFingerprint {
  ssid, securityType (open/WEP/WPA2-P/WPA3-P/WPA2-E/WPA3-E/transition)
  knownBSSIDs: [BSSID: firstSeen, lastSeen, band, OUI]
  gatewayIPv4, gatewayMAC, subnet (CIDR), dhcpRouter
  dnsServers, searchDomains
  captiveBehavior: none | portal(host pattern)
  trust: trusted | known | untrusted
}
```

**Gateway MAC is the strongest anchor** (but needs root on current macOS, see §7; without it we
rely on gateway IP + subnet + DNS). In a mesh or enterprise network, the user roams
between many BSSIDs, but they all bridge to the same router, so gateway IP + gateway MAC +
subnet stay stable. An Evil Twin almost always has its own router (different gateway MAC
and usually a different subnet or DNS). So:

- New BSSID + same gateway MAC/subnet/DNS → normal roaming; silently add the BSSID.
- New BSSID + different gateway fingerprint on a known SSID → suspicious.

### 3.2 Detectors (macOS)

| Detector | Signal (all passive unless noted) | Main false-positive guard |
|---|---|---|
| **Open / weak network** | Connected `CWInterface.security()` is none/WEP/dynamic WEP | Trusted list; lower severity when a full-tunnel VPN is active |
| **Security downgrade (Evil Twin, strong)** | Same SSID seen in scan cache with weaker security than the known fingerprint (e.g. WPA2 known, open seen) | Treat WPA2/WPA3 transition mode as the same family; only downgrade to open/WEP or Enterprise→Personal counts |
| **Evil Twin (fingerprint)** | Connected to a known SSID, new BSSID, AND gateway MAC/subnet/DNS differ | Requires ≥2 mismatched fields; ignore big public SSIDs (see below); offer "My router changed" re-learn |
| **Evil Twin (weak signals)** | New BSSID with different OUI vendor than all known BSSIDs; sudden much stronger twin | Score only, never alert alone (mesh kits use locally administered/virtual MACs and mixed vendors) |
| **Gateway change** | Gateway MAC changes while SSID+BSSID+IP stay the same | Debounce; ignore during DHCP renew window; one re-check before alert |
| **ARP spoof** | Gateway IP's MAC changes mid-session, or gateway MAC also maps to another LAN IP | Ignore proxy-ARP networks (many IPs → one MAC from the start of the session, common in hotels with client isolation); only flag *changes* |
| **DNS hijack** | NXDOMAIN canary: resolve a random name with a random TLD (not `.invalid`, which the local resolver may answer itself); an answer means rewriting. Also DNS servers changing mid-session | Suppressed while captive state is `portal`; flag only after `online` |
| **TLS interception / SSL strip** | Probe: HTTPS to a few large, stable sites; check the chain ends in a system-trusted root and the leaf's issuer is expected. HTTP→HTTPS redirect check on one well-known HSTS domain | Corporate TLS inspection (MDM-installed roots, e.g. Zscaler) is legit: if the root is from a configuration profile, show "corporate inspection" info, not danger |
| **Local exposure** | Sharing services on (File/Screen Sharing, Remote Login, Remote Management, Media Sharing), firewall off / stealth off, listening sockets reachable on the Wi-Fi IP (self-probe of common ports) | Only warn on untrusted networks; on trusted, show as info in dashboard |
| **Inbound LAN scan** (helper, v0.3) | BPF sees SYNs from one LAN host to many local ports, or ARP sweeps | Thresholds per minute; ignore gateway and mDNS/SSDP |

Big public SSIDs ("xfinitywifi", airport/chain names): many unrelated APs share them, so the
Evil-Twin fingerprint check cannot work. These networks are untrusted by nature; we show the
"open network" advice instead of a twin alert.

### 3.3 Captive portal state machine

```
JOINED ──► PROBING ──► ONLINE         (captive check returns expected "Success" body)
                  └──► PORTAL ──(user logs in, re-probe on 30 s/60 s/120 s)──► ONLINE
                                └─(no change for 10 min)──► stays PORTAL, no alerts
```

- Probe: HTTP GET to Apple's captive check URL (the same one macOS uses), expect the known body.
- While `PORTAL`: DNS rewrites and HTTP redirects are expected → suppress DNS/TLS findings,
  but still show the "open network, use your VPN" advice.
- A legit portal usually redirects to a host on the local subnet or a known portal vendor
  domain over HTTPS. Redirects to a look-alike login page of a big brand are flagged.
- After `ONLINE`: any NXDOMAIN rewrite, TLS chain failure or HTTPS→HTTP downgrade is a real
  finding.

### 3.4 Probes: minimal, private, VPN-safe

- Run only on network change (and once after portal login), never in a loop.
- Use normal system networking (URLSession / Network.framework). If a corporate VPN is up,
  probes follow the VPN routes like any app — we never bind to an interface or touch routes.
- Payloads contain no SSID/BSSID/LAN data; targets are fixed public hosts (Apple captive
  URL, a few large HTTPS sites). Users can turn probes off (detection degrades to passive only).
- No active Wi-Fi scans by default: we read `cachedScanResults()` when the OS posts
  `scanCacheUpdated`. Active scans take the radio off-channel and can add latency, so
  "Scan now" is a manual button only.

### 3.5 VPN awareness (read-only)

- Do **not** use "a `utun` interface exists" as the signal: macOS keeps several `utun`
  interfaces for system services (iCloud Private Relay, Continuity, etc.).
- Instead read `State:/Network/Global/IPv4` (and IPv6): if `PrimaryInterface` is a
  `utun`/`ipsec`/`ppp` interface → full-tunnel VPN active. If a tunnel interface has an
  address but is not primary → split-tunnel VPN (partial protection).
- Effect: only on alert wording and severity (e.g. "Open network – your VPN is on, traffic is
  protected" vs "Turn on your company VPN before working"). No VPN API is ever called that
  writes anything; we do not use `NEVPNManager` at all.

### 3.6 Alert policy

- Severity: `info` (dashboard only), `caution` (menu bar icon change), `danger` (notification).
- Score = sum of finding weights × context (trusted ×0.2, VPN full-tunnel ×0.5, portal state
  suppresses DNS/TLS). Thresholds tuned with fixtures.
- Dedupe per (network, finding type); cooldown 30 min; "Don't warn me again for this network".
- Every alert shows evidence ("Gateway MAC changed from aa:… to bb:… at 14:02") and one
  clear action (disconnect, don't enter passwords, turn on VPN, mark as trusted).

### 3.7 Privacy & storage

- SQLite (or SwiftData) in the app container; 30-day retention; no SSIDs in OS unified logs
  (use `privacy: .private` in `Logger`).
- Export is a local file the user saves; nothing is uploaded.

---

## 4. Feature parity matrix

| Capability | macOS (Developer ID) | macOS (MAS Lite) | iOS / iPadOS |
|---|---|---|---|
| Current SSID/BSSID/security | Yes (CoreWLAN + Location) | Yes | Yes: `NEHotspotNetwork.fetchCurrent()` + `wifi-info` entitlement + Location; security only as `isSecure` |
| Nearby networks scan | Yes (scan cache) | Yes | **No** (`NEHotspotHelper` needs a special entitlement Apple rarely grants) |
| Security-downgrade Evil Twin | Yes | Yes | **No** (needs scan) |
| Gateway IP | Yes | Yes | Yes (NWPath gateways) [verify] |
| Gateway MAC / ARP table | Helper only (root) | **No** | **No** (ARP access blocked; MACs masked) |
| ARP spoof / gateway-MAC Evil Twin | Yes | Likely | **No** — fallback: gateway IP + subnet + DNS fingerprint |
| DNS hijack (NXDOMAIN canary) | Yes | Yes | Yes |
| Captive portal state | Yes | Yes | Yes (own probe) |
| TLS interception check | Yes | Yes | Yes (cannot inspect user-installed roots list, only chain result) |
| VPN awareness | Yes (SCDynamicStore) | Yes | Heuristic only (scoped proxy settings keys) |
| Local exposure audit | Full | Partial | **No** (sandbox; iOS has no listening services to audit anyway) |
| Inbound scan detection (BPF) | Yes (helper, opt-in) | No | No |
| Continuous background monitoring | Yes (menu bar agent) | Yes | **No** — runs when app is active; Shortcuts "When I join Wi-Fi" automation can open the app; BG refresh is best-effort |
| Alerts | Notifications | Notifications | Notifications (only when the app gets to run) |
| Trusted networks, history, policy | Shared (WifiShieldKit) | Shared | Shared |

Conclusion: iOS/iPadOS is a "check this network" companion (open network, DNS hijack,
captive state, TLS check, VPN reminder), not a continuous monitor. Shared code is the whole
core (models, detectors, trust, policy, probes, store); only sensors differ.

---

## 5. MVP roadmap (macOS)

Target: macOS 14+ (SwiftUI `MenuBarExtra`, Observation, `SMAppService`). Swift 6, strict concurrency.

**M0 — Spike (1–2 weeks)**: confirm every [verify] item on macOS 14 and the latest release,
both sandboxed and Developer ID: CoreWLAN fields with/without Location, `scanCacheUpdated`
frequency, sysctl ARP read in sandbox, NWPath gateways, Local Network prompt behaviour,
firewall/sharing state reads. Measure CPU/energy with Instruments. Output: go/no-go per detector.

**v0.1 — MVP (P0)**
1. Menu bar app: status icon (safe / caution / danger), current network card, VPN state.
2. Onboarding: Location + Notifications + Local Network permissions, with plain reasons.
3. Event pipeline + snapshot collector (CoreWLAN, SCDynamicStore, sysctl ARP, NWPath).
4. Detectors: open/weak network, security-downgrade twin, fingerprint twin, gateway change,
   ARP spoof (table-based), DNS hijack canary, captive state machine.
5. Trusted networks (mark from menu bar, learned fingerprint, "router changed" re-learn).
6. VPN-aware wording (read-only).
7. Notifications with evidence and one action; dedupe/cooldown.
8. Local event log (30 days), no telemetry.
9. Fixture-based test suite for detectors (mesh home, enterprise roaming, hotel portal,
   evil twin, proxy-ARP hotel, corporate TLS inspection).

**v0.2 (P1)**
- Dashboard window: history timeline, per-network details, evidence view.
- TLS interception probe with corporate-root handling.
- Local exposure audit (sharing services, firewall, self-probe of LAN-listening ports).
- Settings: probes on/off, sensitivity, launch at login.
- Sparkle updates, notarized DMG pipeline.

**v0.3 (P2)**
- Optional privileged helper (SMAppService): BPF read-only ARP sniffing (real-time spoof
  detection) and inbound LAN scan detection.
- MAS "Lite" build evaluation.

**Phase 2 — iOS/iPadOS**
- Reuse WifiShieldKit; iOS adapters; "Check this network" flow, Shortcuts automation guide,
  widget with last check result.

### Non-goals (all phases)
- Any VPN creation/management, routing changes, traffic proxying or filtering.
- Cloud threat intelligence or any upload of network metadata.
- Blocking or auto-disconnecting networks (we advise; the user acts). Possible later as an
  explicit opt-in "disconnect on danger" using CoreWLAN `disassociate()`.

---

## 7. M0 spike results (macOS 27.2, Apple Silicon, Command Line Tools only)

| Item | Result | Consequence |
|---|---|---|
| CoreWLAN without Location permission | SSID/BSSID nil for the current network and all 42 scan-cache entries; security, RSSI, channel readable | Onboarding must request Location; without it only "open network" works (on a placeholder identity) |
| `cachedScanResults()` | Populated by the OS without us scanning | Passive Evil-Twin downgrade detection is feasible |
| ARP / NDP tables (sysctl `NET_RT_FLAGS`, `arp -an`, `ndp -an`) | **Empty / MAC masked (`2:0:0:0:0:0`) for unprivileged processes**, even right after pinging the gateway | Gateway MAC is optional in the model; ARP spoof detection requires the root helper (v0.3). Fingerprints use gateway IP + subnet + DNS until then |
| `/dev/bpf*` | `crw------- root` | BPF needs the helper, as planned |
| `utun0…utun8` | Present with no VPN running | Confirms VPN detection must use PrimaryInterface + network services, not interface names |
| SCDynamicStore | `PrimaryInterface`, `Router`, `ServerAddresses`, interface `Addresses`/`SubnetMasks` readable | Gateway, subnet, DNS and VPN state work without privileges |
| Random-TLD canary | Real NXDOMAIN from the network resolver in ~38 ms | DNS-hijack canary is cheap |
| Full CLI pass (snapshot + captive probe + DNS canary) | ~0.55 s wall time | Fine for on-change execution |
| Menu bar app at rest (Debug build, `top` every 10 s for 2 min) | 0.0 % CPU, 0 idle wakeups, power 0.0, 18 MB footprint; 0.15 s total CPU over 2 min 14 s including launch and the first full check | Meets "zero impact" at rest; still to measure: a Release build under repeated network changes, with Instruments Energy Log |
| Swift Testing with CLT only | Works, but the TestingMacros plugin is found intermittently | `scripts/test.sh` passes `-plugin-path` explicitly |

Verified later with the app bundle (ad-hoc signed Debug build, macOS 27.2): after the user
grants Location in onboarding, CoreWLAN returns the SSID/BSSID and the app learns the network
(`trust.json`, mode 0600). Log noise seen on launch is harmless: AppIntents/`linkd.autoShortcut`
4097 errors (the app has no App Intents) and an `_NSGlassEffectWindow makeKeyWindow` warning
from the system menu window.

Still to verify: sandbox behaviour of CoreWLAN/SCDynamicStore, Local Network prompt, the System
Settings URL for the VPN pane, hardened runtime on Developer ID builds.

## 8. Implementation status

`Packages/WifiShieldKit` (Swift 6, tests with Swift Testing, TDD):

- `WSCore` (pure): models, `OpenNetworkDetector`, `SecurityDowngradeDetector`, `EvilTwinDetector`,
  `GatewayChangeDetector` (ARP spoof), `DNSHijackDetector` + `DNSCanary`, `CaptivePortalStateMachine`,
  `VPNStateClassifier`, `AlertPolicy`, `NotificationThrottler`, `TrustStore`, `DetectionEngine`,
  `MACAddress`, `Subnet`.
- `WSProbes`: `CaptiveProbe`, `DNSCanaryProbe` (thin I/O, tested classifiers).
- `WSMacOS`: `SecurityMapping`, `DynamicStoreParser` (tested), `MacSnapshotProvider` (live, read-only).
- `wifishield` CLI: one detection pass on the current Mac.

The module split differs slightly from §1.1: models/detection/trust/policy live in one pure
`WSCore` target for now; split later if it grows.
