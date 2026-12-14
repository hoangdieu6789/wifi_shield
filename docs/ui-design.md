# WifiShield — UI/UX Design (macOS MVP)

Status: draft for review. Implementation target: SwiftUI, macOS 14+.
Interactive mockup: [docs/mockups/wifishield-ui.html](mockups/wifishield-ui.html) (open in a browser).

Sources: `ui-ux-pro-max` (style direction, accessibility and state guidelines), Apple macOS
conventions for menu bar extras and SF Symbols. The skill database had no SwiftUI entries for
`MenuBarExtra` or SF Symbols; those parts follow Apple platform conventions, not the database.
Its suggested web palette and fonts were not used: a native utility should look like macOS.

---

## 1. Principles

1. **Quiet when safe, clear when not.** The app lives in the menu bar. Safe = no noise.
   Only `danger` interrupts (system notification); `caution` changes the menu bar icon only.
2. **One verdict, one action.** Every state answers "Is this network OK?" in one sentence and
   offers at most one primary action. Evidence is one click away, never in the way.
3. **Advise, never control.** We do not disconnect, change VPN, or touch settings. Actions open
   the relevant System Settings pane or update WifiShield's own data (trust, mute, relearn).
4. **Never color alone.** Status = SF Symbol shape + text + color (WCAG "color only" rule).
5. **Honest about limits.** When a permission is missing, say what we cannot check
   ("Limited") instead of showing a misleading "Safe".
6. **Native first.** SF Pro, SF Symbols, system semantic colors, standard materials and
   controls. Light and Dark Mode come from the system; no custom theme.

---

## 2. Status vocabulary

| State | When | Menu bar symbol | Color (semantic) | Verdict copy |
|---|---|---|---|---|
| Safe | No alerts | `checkmark.shield` | `.green` | "This network looks safe." |
| Caution | Highest alert is `caution` | `exclamationmark.shield` | `.orange` | "Be careful on this network." |
| Danger | Any `danger` alert | `xmark.shield.fill` | `.red` | "This network may be under attack." |
| Limited | Location permission missing | `shield.lefthalf.filled` | `.secondary` | "Some checks are off. Allow Location to check network names." |
| Checking | Probes running after a network change | `shield` + small progress | `.secondary` | "Checking this network…" |
| Off | Wi-Fi off / not connected | `shield.slash` | `.secondary` | "Not connected to Wi-Fi." |

Menu bar icon is a **template image** (monochrome, adapts to menu bar appearance), per macOS
convention. State is carried by the symbol shape; color appears only inside the popover.
VoiceOver label: "WifiShield, <state>".

---

## 3. Surfaces

### 3.1 Menu bar popover — *Monitor* surface (primary)

`MenuBarExtra` with `.menuBarExtraStyle(.window)`, width 340 pt, height fits content.

```
┌──────────────────────────────────────┐
│ [symbol]  This network looks safe.   │  ← verdict (title3, semibold) + state symbol
│           Checked 2 min ago · Check now
├──────────────────────────────────────┤
│ HomeNet                     Trusted ✓│  ← network name (or "Name hidden")
│ WPA2 Personal · Router 192.168.1.1   │  ← secondary text
│ VPN: Off          Internet: Online   │
├──────────────────────────────────────┤
│ (alerts, most severe first)          │  ← only when there are alerts
│ ▲ Open network                       │
│   Others nearby can see unencrypted  │
│   traffic. Turn on your VPN.         │
│   [Open VPN Settings]   Details ›    │
├──────────────────────────────────────┤
│ Trust this network          [toggle] │
│ Dashboard…     Settings…      Quit   │
└──────────────────────────────────────┘
```

Rules:
- Max 3 alert rows; "+N more in Dashboard" after that.
- Alert row = symbol + title + one-sentence explanation + one button + "Details ›".
- "Trust this network" is disabled (with help text) while a `danger` alert is active: users
  must not be nudged into trusting a suspected evil twin.
- Keyboard: Tab order follows visual order; Esc closes; ⌘, opens Settings; ⌘D opens Dashboard.

### 3.2 Onboarding — *Configure* surface

A small window (520 × 420 pt), 4 steps, every step skippable ("Not now"), Back always available.

1. **Welcome** — what WifiShield does in two sentences; the privacy promise:
   "Everything runs on this Mac. WifiShield never sends your network data anywhere and never
   changes your VPN." Primary: "Continue".
2. **Location** — why: "macOS hides Wi-Fi network names unless an app has Location access.
   WifiShield uses it only to read network names. Your location is never stored."
   Primary: "Allow Location…" (triggers the system prompt). Secondary: "Not now".
   If skipped: explain which checks are off (fake network detection).
3. **Notifications** — "We only notify you about dangerous networks, never about safe ones."
   Primary: "Allow Notifications…".
4. **Done** — current network verdict + "WifiShield lives in the menu bar" with a pointer to
   the icon. Optional "Launch at login" checkbox (default on).

Denied permissions are not nagged; the popover shows the Limited state with a "Fix…" link.

### 3.3 System notification (danger only)

Title/body are short, name the network, and say what to do. Actions open settings or update
WifiShield data only.

| Finding | Title | Body | Actions |
|---|---|---|---|
| evilTwinSuspected | Possible fake Wi-Fi: "HomeNet" | This "HomeNet" uses a different router than usual. Don't enter passwords. | Open Wi-Fi Settings · It's my new router · Details |
| securityDowngrade (connected) | "HomeNet" is not secured like before | It used a password before; this one is open. Disconnect now. | Open Wi-Fi Settings · Details |
| arpSpoofSuspected | Traffic may be intercepted on "Cafe" | Another device is pretending to be the router. Disconnect or turn on your VPN. | Open Wi-Fi Settings · Details |
| dnsHijack | Web addresses are being redirected on "Cafe" | Sites may be fake. Don't log in to anything on this network. | Open Wi-Fi Settings · Details |

With a full-tunnel VPN active these become `caution` (no notification), per `AlertPolicy`.
Cooldown 30 min per network + finding; "Don't warn me again for this network" lives in Details.

### 3.4 Dashboard window — *Monitor* (primary) + *Inspect* (secondary)

`NavigationSplitView`, 760 × 520 pt minimum. Sidebar:

- **This Network** — verdict, fingerprint table (security, BSSID, router IP, subnet, DNS,
  VPN, captive state), and a **checks list**: each check shows Passed / Warning / Not
  available + one line of why. "Not available" explains the missing permission or helper.
- **Alerts** — chronological list (last 30 days), filter by severity; selecting one shows the
  evidence ("Router changed from 192.168.1.1 to 10.0.0.1 at 14:02") and actions
  (Mute for this network, It's my new router).
- **Networks** — table of learned networks: name, trusted toggle, last seen, access points
  count; actions Forget / Relearn router. Empty state: "Networks you join will appear here."

No charts in MVP: nothing to decide from them yet (avoid data slop).

### 3.5 Settings — *Configure*

`Settings` scene with tabs:
- **General**: Launch at login; Run network probes (captive + DNS check) on/off with a
  one-line explanation of what is sent ("a request to captive.apple.com and one DNS lookup
  of a random name; nothing about your network").
- **Notifications**: Notify on danger (on); Play sound (off).
- **Privacy**: "All data stays on this Mac." Keep history for 30 days; Clear history…;
  Forget all networks….
- **About**: version, link to source, no telemetry statement.

---

## 4. Copy rules

- Plain words: "fake Wi-Fi", "router", "redirected". Avoid "ARP", "BSSID", "NXDOMAIN" in
  titles; technical terms appear only in Details.
- Name the network in quotes. Say what to do in the imperative ("Disconnect now").
- Never claim certainty we do not have: "may be", "possible" for heuristic findings.
- Advice by finding (`AlertAdvice`): `disconnect` → "Disconnect now";
  `enableVPN` → "Turn on your VPN"; `doNotConnect` → "Don't join "X" here";
  `none` (VPN protects) → "Your VPN protects your traffic."

---

## 5. Visual system

| Token | Value |
|---|---|
| Font | SF Pro (system). Verdict `.title3.weight(.semibold)`, body `.body`, details `.callout`/`.caption` with `.secondary` |
| Numbers / addresses | `.monospacedDigit()`; IP/MAC in `.system(.callout, design: .monospaced)` |
| Colors | System semantic only: `.primary`, `.secondary`, `.green`, `.orange`, `.red`, `.accentColor`. No hard-coded hex |
| Spacing | 4 / 8 / 12 / 16 / 20 pt rhythm; popover padding 16 pt; row spacing 8 pt |
| Corners | System defaults (`GroupBox`, buttons); no custom large radii |
| Materials | Popover uses the system window material; no extra blur layers |
| Icons | SF Symbols only, one weight per level; hierarchical rendering for status symbols |
| Motion | Cross-fade 150 ms on state change; no looping animation except the system `ProgressView`; honor Reduce Motion (no animation) |

---

## 6. Accessibility checklist (from ui-ux-pro-max, adapted to macOS)

- [ ] Status never conveyed by color alone (symbol + text).
- [ ] Every icon-only control has `.accessibilityLabel`; decorative symbols next to text are hidden.
- [ ] VoiceOver reads the verdict first, then the network, then alerts (focus order = visual order).
- [ ] Full keyboard operation in popover, onboarding, dashboard, settings; visible focus rings.
- [ ] Text contrast ≥ 4.5:1 in Light and Dark Mode (system colors on system backgrounds;
      verify orange text on light backgrounds — use symbol color + primary text if it fails).
- [ ] Reduce Motion: no transitions.
- [ ] Layout survives larger text (no fixed-height rows).
- [ ] Loading states show `ProgressView`, never a blank area; empty states explain and offer an action.
- [ ] SwiftUI previews for every state: safe, caution, danger, limited, checking, off × light/dark.

---

## 7. Open questions for review

1. Popover only, or also a small native menu (right-click) for Quit/Settings?
2. Should "Launch at login" default to on?
3. Is "It's my new router" clear enough for non-technical users?
