# Multi-Display Stream Deck Add-On

Adds a **5x2 Priority Apps touch grid** with **1-tap open**, **automatic multi-monitor screen selection**, and **2-tap close** to PhoneBox on Windows — without recompiling the Android APK or the desktop agent.

## Features

- **1-Tap Open**: Launches or focuses an app immediately when you have a single display.
- **Automatic Screen Picker (2+ Displays)**: Uses `System.Windows.Forms.Screen.AllScreens` (Per-Monitor V2 DPI-aware) and WMI monitor names (`WmiMonitorID`). When an external monitor is plugged in, tapping an app asks which display to open it on and moves the window onto that monitor's working area.
- **2-Tap Close**: Double-tap any app tile (within 260 ms) to close its main window gracefully and clean up leftover processes.
- **Real App Icons**: Extracts 48x48 PNG icons from desktop `.exe` files and Microsoft Store / MSIX package assets automatically.
- **Live Display Bar**: Polls attached monitors every 5 seconds only while the **Priority Apps** page is visible.
- **Remote Mouse, Trackpad & Live Keyboard (`Mouse & Keys` page)**: Full precision touch trackpad (drag, tap click, 2-finger right-click & scroll), dedicated **L-Click / R-Click / Scroll**, arrow keys (`↑ ↓ ← →`), `Enter / Tab / Space / Esc / Alt+Tab / Ctrl+W / Win+D`, and a live **Type on PC** box that sends text straight to the active PC window using Windows `SendInput` (`remote-input.ps1`).

## Install

1. Make sure PhoneBox is installed and running (`irm https://raw.githubusercontent.com/ersinkoc/phonebox/main/setup.ps1 | iex`).
2. Run the deck installer from PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\extras\multi-display-deck\install-deck.ps1
```

## Customize Your Apps

Copy `apps.example.json` and edit the `id`, `label`, `color`, `cmd` (supports `%LOCALAPPDATA%`, `%ProgramFiles%`, and `shell:AppsFolder\...`), and `procs` array, then pass `-AppsConfig .\my-apps.json`:

```powershell
powershell -ExecutionPolicy Bypass -File .\extras\multi-display-deck\install-deck.ps1 -AppsConfig .\my-apps.json
```
