<p align="center"><img src="agent/PhoneBox.Agent/phonebox.ico" width="72" alt="Old Phone Streaming Deck icon"></p>

<h1 align="center">Old Phone Streaming Deck</h1>

<p align="center">
  <b>Turn an old Android phone into a wireless Stream Deck, Multi-Display App Launcher, and PC Command Center.</b><br>
  1-tap open with automatic 2nd-screen picker · 2-tap close · USB + Wi-Fi auto-fallback · No root or cloud account.
</p>

<p align="center">
  <a href="#whats-new-in-this-edition"><b>What's New</b></a> ·
  <a href="#quick-start"><b>Quick Start</b></a> ·
  <a href="extras/multi-display-deck/README.md"><b>Multi-Display Deck Guide</b></a> ·
  <a href="#screenshots"><b>Screenshots</b></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Windows%20%C2%B7%20Linux%20%C2%B7%20macOS-.NET%2010-512bd4" alt="Windows, Linux, macOS; .NET 10">
  <img src="https://img.shields.io/badge/Android-5%2B%20(Tested%20on%20Redmi%20Note%204)-3ddc84" alt="Android 5+">
  <img src="https://img.shields.io/badge/Multi--Display-Screen%20Picker-2dd4bf" alt="Multi-Display Screen Picker">
  <img src="https://img.shields.io/badge/Gesture-1--Tap%20Open%20%2F%202--Tap%20Close-ef4444" alt="1-Tap Open / 2-Tap Close">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

<p align="center"><img src="docs/hero-0.6.png" width="900" alt="Old Phone Streaming Deck running on desk phones"><br>
<sub>Built on <a href="https://github.com/ersinkoc/phonebox">PhoneBox</a> with custom Windows Multi-Display &amp; Double-Tap Deck extensions.</sub></p>

---

## Why buy a \$150 Stream Deck when you have an old phone in a drawer?

Most desk-panel apps just show static system stats or require paid subscriptions. **Old Phone Streaming Deck** turns any Android 5+ phone (tested daily on a **Xiaomi Redmi Note 4 / `mido` running Android 15**) into a **zero-latency wireless touch deck** with smart multi-monitor window placement and instant app control.

## What's New in This Edition

| Upgrade | What it does | Why it matters |
|---|---|---|
| **Smart Multi-Display Screen Picker** | Automatically detects attached monitors via DPI-aware `Screen.AllScreens` + WMI monitor names (`WmiMonitorID`). | Plugged into an external monitor? Tapping any app pops up a screen chooser on your phone (`Screen 1 · Main Display` vs `Screen 2 · External`) and moves the window straight onto that monitor. On 1 screen, it launches immediately with no popup. |
| **1-Tap Open / 2-Tap Close** | Single tap launches or brings an app to the front; a quick double-tap (`< 260 ms`) closes its window gracefully (`CloseMainWindow`) and cleans up tray/background processes. | Start and kill heavy apps (browsers, IDEs, AI clients) from your desk phone without touching the mouse or `Alt+Tab`. |
| **5×2 Priority Apps Grid + Real Icons** | Automatically extracts 48×48 PNG icons from desktop `.exe` apps and Microsoft Store / MSIX packages (`shell:AppsFolder\...`) into a responsive touch grid. | Zero manual icon hunting — supports Win32, Electron, Squirrel, and Store/UWP apps (Chrome, Terminal, Figma, ChatGPT, Antigravity, Blip, Wispr Flow, etc.). |
| **Live Display Status Bar** | A lightweight `Displays` command widget checks connected screens every 5 seconds *only while you look at the deck page* and pushes live monitor info over `/api/push/monitors`. | Zero background CPU waste when your phone is on another page. |
| **Remote Mouse, Trackpad & Live Keyboard** | A dedicated **Mouse & Keys** page (1-tap jump from the deck) combines PhoneBox's precision WebSocket trackpad with a live **Type on PC** keyboard box (`SendInput`), arrow/navigation D-pad, mouse buttons, and `Alt+Tab` / `Ctrl+W` / `Desktop` controls. | Control your PC from across the room after launching an app — move the cursor, scroll, type queries, and select any menu option without getting up. |
| **Seamless USB + Wireless Failover** | Pair once over USB, enable Wi-Fi (`:8766` pinned TLS), and unplug anytime. | Works completely wireless on your desk charger, and automatically falls back to USB if plugged back in. |

---

## Quick Start

### 1. Install the PhoneBox Desktop Agent & Android App

**Windows 10/11 (PowerShell — normal user window):**

```powershell
irm https://raw.githubusercontent.com/ersinkoc/phonebox/main/setup.ps1 | iex
```

**Linux / macOS:**

```sh
curl -fsSL https://raw.githubusercontent.com/ersinkoc/phonebox/main/setup.sh | bash
```

### 2. Install the Multi-Display Priority Apps Deck (Windows)

Clone this repository and run the 1-command deck installer:

```powershell
git clone https://github.com/Shubhamd7744/old-phone-streaming-deck.git
cd old-phone-streaming-deck
powershell -ExecutionPolicy Bypass -File .\extras\multi-display-deck\install-deck.ps1
```

This sets up:
- [check-monitors.ps1](extras/multi-display-deck/check-monitors.ps1) — DPI-aware multi-monitor detection + live `/api/push/monitors` feed
- [launch-on-screen.ps1](extras/multi-display-deck/launch-on-screen.ps1) & [launch-on-screen.vbs](extras/multi-display-deck/launch-on-screen.vbs) — silent, zero-flash app launcher, cross-monitor window placer, and double-tap closer
- [remote-input.ps1](extras/multi-display-deck/remote-input.ps1) & [remote-input.vbs](extras/multi-display-deck/remote-input.vbs) — `SendInput` live Unicode keyboard typing & mouse click/scroll backend
- The **Priority Apps** page (with real app icons & 1-tap `Mouse & Keys →` switch) + the **Mouse & Keys** remote trackpad & keyboard page on your phone

> **Customize your own 10 apps:** Edit [extras/multi-display-deck/apps.example.json](extras/multi-display-deck/apps.example.json) and pass `-AppsConfig .\my-apps.json` to `install-deck.ps1`.

### 3. Go Wireless (Optional)

1. Open `http://127.0.0.1:8765` → **General → Wi-Fi & Tailscale** and turn on **Let the phone connect without the USB cable**, click **Save**, then **Restart to apply**.
2. Make sure your home Wi-Fi profile in Windows is **Private** (or allow `PhoneBoxAgent.exe` through Windows Firewall).
3. Unplug your USB cable — your phone stays connected over pinned-TLS HTTPS on port `8766`.

---

## Everything Else Included (from PhoneBox)

| Category | Capabilities |
|---|---|
| **PC Monitoring** | CPU, GPU, RAM, disks, network, ping charts, LibreHardwareMonitor sensors, and live process killer |
| **AI Coding Deck** | Claude, Codex, Antigravity & Grok quotas, reset countdowns, local coding sessions, and remote **Allow / Deny** prompts |
| **Touch Controls** | 142 widgets, 30 templates, per-app volume sliders, mic mute, OBS control, macros, key combos, and trackpad |
| **Everyday Desk Panel** | Now Playing media art & controls, clocks, weather, calendars, pomodoro, RSS feeds, and Home Assistant |

---

## Screenshots

| Home | AI Sessions |
|---|---|
| ![Clock, weather, media and PC metrics](docs/screenshots/home.png) | ![Coding sessions and GitHub activity](docs/screenshots/work.png) |
| **System** | **Visual Layout Editor** |
| ![CPU, GPU, memory and network charts](docs/screenshots/system.png) | ![Pages and widget settings in the visual editor](docs/screenshots/settings-editor.png) |

---

## Security & Privacy

- **Local-first**: Settings stay on `127.0.0.1:8765`. USB traffic uses `adb reverse` over loopback; Wi-Fi uses HTTPS on port `8766` with a pinned self-signed TLS certificate and paired key.
- **No cloud, no telemetry, no account**: Runs strictly between your phone and your PC.
- **Safe parameter passing**: Screen numbers (`0` default, `1..4` screen index, `9` close) are validated against PhoneBox's `ShortcutValues` numeric range gate (`0–9`).

---

## Credits & License

- Built on top of the awesome open-source [PhoneBox](https://github.com/ersinkoc/phonebox) project by [@ersinkoc](https://github.com/ersinkoc).
- Released under the [MIT License](LICENSE).

<p align="center">
  <sub>If turning an old drawer phone into a multi-monitor Stream Deck saved you \$150, drop a ★ Star on the repo!</sub>
</p>
