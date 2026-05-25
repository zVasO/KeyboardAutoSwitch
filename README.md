# KeyboardAutoSwitch

**Automatically switch your macOS keyboard layout based on which physical keyboard you're typing on.**

Type on your built-in keyboard → macOS switches to **French**.
Type on your external keyboard → macOS switches to **U.S. International**.
Every mapping is configurable from a native menu-bar UI.

A lightweight, native menu-bar utility for people who juggle two keyboards with different physical layouts (e.g. a built-in AZERTY laptop keyboard and an external QWERTY keyboard).

> **Platform:** macOS 14 (Sonoma) or later · Apple Silicon & Intel
> **Built with:** Swift + SwiftUI · no third-party dependencies · **builds without Xcode** (Command Line Tools only)

---

## Why

On macOS the keyboard layout ("input source") is a **single global setting** — it isn't tied to a specific keyboard. If you alternate between two keyboards with different physical layouts, you constantly switch the layout by hand. KeyboardAutoSwitch does it for you, automatically, by detecting which keyboard actually produced the keystroke.

## How it works

- **Detects the source keyboard** of each keystroke using IOKit's `IOHIDManager`, identifying devices by Vendor/Product ID. This is **observe-only** — it never intercepts or blocks your typing.
- **Switches the layout** through Carbon's Text Input Services (`TISSelectInputSource`).
- Runs quietly in the **menu bar** (no Dock icon, `LSUIElement`).

```
Keystroke → IOHIDManager (which device?) → look up your mapping → switch input source
```

## Features

- 🎯 **Per-keyboard mapping** — a table of every detected keyboard, each with its own layout picker.
- 🧠 **Smart defaults** — on first sight, built-in keyboards default to French and external keyboards to U.S. International (always editable).
- 🟢 **Live indicator** — see which keyboard is currently active.
- ⚠️ **Self-correcting** — flags a mapping if its layout gets uninstalled; keeps the menu-bar status accurate even when you switch layout manually (⌃Space).
- 🔔 **Optional notifications** on each switch.
- 🚀 **Launch at login** and **start monitoring on launch**.
- ⏯️ **Master on/off toggle** to pause automatic switching anytime.

## Install

No prebuilt release yet — build it from source (quick, no Xcode needed):

```bash
git clone https://github.com/zVasO/KeyboardAutoSwitch.git
cd KeyboardAutoSwitch
make install      # builds the app and copies it to /Applications
open /Applications/KeyboardAutoSwitch.app
```

It appears as a keyboard icon in the menu bar.

## First run: grant permission

The app needs the **Input Monitoring** permission to detect *which* keyboard you type on. It only reads the **source device** of each keystroke to identify it — **it does not record what you type**.

1. Click the menu-bar icon → **Settings… → Permissions**.
2. Click **Request Permission** (or **Open System Settings**).
3. In **System Settings → Privacy & Security → Input Monitoring**, enable **KeyboardAutoSwitch**.
4. Back in the app, click **Re-check** — the status turns green.

## Configure

- **Keyboards** tab — each detected keyboard with a layout picker (the active one is marked green; a ⚠️ appears if a mapped layout is no longer installed).
- **General** tab — launch at login, start monitoring on launch, notifications.
- **Menu bar** — the master **Automatic Switching** toggle.

## Known limitation

The **first keystroke** right after switching keyboards may be interpreted with the *previous* layout — the switch is applied just after that key has already entered the system. Every subsequent keystroke is correct. This is inherent to the observe-then-switch approach (and is shared by similar tools); intercepting keystrokes to fix it would add latency to all typing, which this app deliberately avoids.

## Development

```bash
make build   # compile (swift build)
make test    # run the test suite
make app     # assemble the ad-hoc-signed .app bundle
make run     # build the .app and launch it
make clean   # remove build artifacts
```

### Architecture

The code is split into a testable core library and a thin UI layer:

| Layer | Responsibility |
|-------|----------------|
| `KeyboardAutoSwitchCore` | Models, pure decision logic, persistence, and the IOKit/Carbon integration. |
| `KeyboardAutoSwitch` (executable) | SwiftUI menu bar + settings window. |
| `KeyboardAutoSwitchTests` | swift-testing suite covering the pure logic and read-only system reads. |

Key components: `KeyboardMonitor` (IOKit HID), `InputSourceManager` (Carbon TIS), `MappingStore` (persistence), `SwitchDecision` / `DefaultMappingResolver` (pure logic), `SwitchCoordinator` (the engine), and `AppState` (the SwiftUI bridge).

> **Note on testing without Xcode:** with Command Line Tools only, `swift test` can't run (its runner depends on XCTest, which ships with Xcode). The tests are therefore an *executable* target built on [swift-testing](https://github.com/swiftlang/swift-testing), run via `make test` (`swift run KeyboardAutoSwitchTests`).

## License

MIT — see [LICENSE](LICENSE).
