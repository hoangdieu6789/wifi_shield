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
convention. State is carried by the symbol shape and text; color appears in the Dashboard and notifications.
VoiceOver label: "WifiShield, <state>".

---

## 3. Surfaces

### 3.1 Menu bar menu — *Monitor* surface (primary)

**Decision: a native menu, not a popover.** Apple HIG: "Display a menu — not a popover — when
people click your menu bar extra", unless the functionality is too complex for a menu. Our
content (one verdict, the network, up to three alerts, a few commands) fits a menu. A native
menu is also keyboard and VoiceOver accessible for free, and cheaper to build and maintain.
Reviewed: Apple HIG (menu bar extras), LuLu (simple menu), Little Snitch (rich panel — it shows
live traffic, which we do not), Tailscale (moved rich UI into a real window because menu bar
icons can disappear behind the notch). One click behaviour only (no separate right-click menu):
simpler to learn.

SwiftUI `MenuBarExtra` with the default `.menu` style. Menu item titles use title-style
capitalization (HIG).

```
[symbol] This Network Looks Safe            ← disabled header item
         Checked 2 min ago
───────────────────────────────
HomeNet · WPA2 Personal                     ← disabled info items
Router 192.168.1.1 · VPN Off
───────────────────────────────
[!] Open Network — Turn On Your VPN      ›  ← one item per alert, most severe first (max 3)
      Open VPN Settings…
      Show Details…
      Don't Warn Me on This Network
───────────────────────────────
✓ Trust This Network                        ← disabled while a danger alert is active
Check Now                              ⌘R
───────────────────────────────
Open Dashboard…                        ⌘D
Settings…                              ⌘,
───────────────────────────────
Quit WifiShield                        ⌘Q
```

Rules:
- Same set of command items in every state; unavailable ones are disabled, not hidden (HIG).
- Alert items open a submenu with the actions; full evidence lives in the Dashboard.
- Limited: header "Some Checks Are Off" plus an "Allow Location Access…" item.
  Off: header "Not Connected to Wi-Fi" plus "Open Wi-Fi Settings…".
- Menu images are template symbols, so state is carried by symbol shape + text. Color is used
  in the Dashboard and notifications.
- **The menu bar icon is not the only way in** (it can be hidden by the notch or by the user):
  launching WifiShield again from Spotlight/Launchpad opens the Dashboard, and danger alerts
  always arrive as notifications. Settings has "Show WifiShield in the menu bar" (on by default,
  offered during onboarding).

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
   the icon. Checkboxes "Launch at login" and "Show in the menu bar", both on by default
   (decided in review).

Denied permissions are not nagged; the menu shows the Limited state with an "Allow Location Access…" item.

### 3.3 System notification (danger only)

Title/body are short, name the network, and say what to do. Actions open settings or update
WifiShield data only.

| Finding | Title | Body | Actions |
|---|---|---|---|
| evilTwinSuspected | Possible fake Wi-Fi: "HomeNet" | This "HomeNet" uses a different router than usual. Don't enter passwords. | Open Wi-Fi Settings · I Changed My Router · Details |
| securityDowngrade (connected) | "HomeNet" is not secured like before | It used a password before; this one is open. Disconnect now. | Open Wi-Fi Settings · Details |
| arpSpoofSuspected | Traffic may be intercepted on "Cafe" | Another device is pretending to be the router. Disconnect or turn on your VPN. | Open Wi-Fi Settings · Details |
| dnsHijack | Web addresses are being redirected on "Cafe" | Sites may be fake. Don't log in to anything on this network. | Open Wi-Fi Settings · Details |

With a full-tunnel VPN active these become `caution` (no notification), per `AlertPolicy`.
Cooldown 30 min per network + finding; "Don't Warn Me on This Network" lives in the alert submenu and Details.

"I Changed My Router" replaces the earlier "It's my new router" (review: not clear enough). It
re-learns the router for this network; it is the only way to accept a router change.

### 3.4 Dashboard window — *Monitor* (primary) + *Inspect* (secondary)

`NavigationSplitView`, 760 × 520 pt minimum. Sidebar:

- **This Network** — verdict, fingerprint table (security, BSSID, router IP, subnet, DNS,
  VPN, captive state), and a **checks list**: each check shows Passed / Warning / Not
  available + one line of why. "Not available" explains the missing permission or helper.
- **Alerts** — chronological list (last 30 days), filter by severity; selecting one shows the
  evidence ("Router changed from 192.168.1.1 to 10.0.0.1 at 14:02") and actions
  (Don't Warn Me on This Network, I Changed My Router).
- **Networks** — table of learned networks: name, trusted toggle, last seen, access points
  count; actions Forget / Relearn router. Empty state: "Networks you join will appear here."

No charts in MVP: nothing to decide from them yet (avoid data slop).

### 3.5 Settings — *Configure*

`Settings` scene with tabs:
- **General**: Launch at login (default on); Show in the menu bar (default on); Run network probes (captive + DNS check) on/off with a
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
| Spacing | 4 / 8 / 12 / 16 / 20 pt rhythm in windows (menu spacing is system-defined) |
| Corners | System defaults (`GroupBox`, buttons); no custom large radii |
| Materials | System menu and window materials only; no extra blur layers |
| Icons | SF Symbols only, one weight per level; hierarchical rendering for status symbols |
| Motion | Cross-fade 150 ms on state change; no looping animation except the system `ProgressView`; honor Reduce Motion (no animation) |

---

## 6. Accessibility checklist (from ui-ux-pro-max, adapted to macOS)

- [ ] Status never conveyed by color alone (symbol + text).
- [ ] Every icon-only control has `.accessibilityLabel`; decorative symbols next to text are hidden.
- [ ] VoiceOver reads the verdict first, then the network, then alerts (focus order = visual order).
- [ ] Full keyboard operation in menu, onboarding, dashboard, settings; visible focus rings.
- [ ] Text contrast ≥ 4.5:1 in Light and Dark Mode (system colors on system backgrounds;
      verify orange text on light backgrounds — use symbol color + primary text if it fails).
- [ ] Reduce Motion: no transitions.
- [ ] Layout survives larger text (no fixed-height rows).
- [ ] Loading states show `ProgressView`, never a blank area; empty states explain and offer an action.
- [ ] SwiftUI previews for every state: safe, caution, danger, limited, checking, off × light/dark.

---

## 7. Review decisions

1. Menu bar UI: **native menu** (HIG), not a popover; one click behaviour; Dashboard reachable
   from Spotlight/Launchpad too. Based on HIG, LuLu, Little Snitch, Tailscale (see §3.1).
2. Launch at login: **on by default**, visible as a checkbox in onboarding and Settings.
3. "It's my new router" was unclear → **"I Changed My Router"**.
