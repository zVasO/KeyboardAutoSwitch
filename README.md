# KeyboardAutoSwitch

Automatically switches the macOS keyboard layout based on **which physical keyboard** you type on.
Built-in keyboard → French, external keyboard → U.S. International (fully configurable).

Menu-bar utility. macOS 14+. No Xcode required to build (Command Line Tools only).

## Build & install

```bash
make app        # builds KeyboardAutoSwitch.app (ad-hoc signed)
make install    # copies it to /Applications
```

Then launch **KeyboardAutoSwitch** from /Applications. It appears as a keyboard icon in the menu bar (no Dock icon).

## First run: grant permission

The app needs **Input Monitoring** to detect which keyboard you type on (it only reads the
*source device* of each keystroke to identify it — it does not log what you type).

1. Open the menu-bar icon → **Settings… → Permissions**.
2. Click **Request Permission** (or **Open System Settings**).
3. In **System Settings → Privacy & Security → Input Monitoring**, enable **KeyboardAutoSwitch**.
4. Back in the app, click **Re-check**.

## Configure

- **Keyboards tab**: each detected keyboard with a layout picker. The active keyboard is marked green.
- **General tab**: launch at login, start monitoring on launch, notifications.
- **Menu bar**: master **Automatic Switching** toggle.

## Known limitation

The **first keystroke** right after switching keyboards may be interpreted with the previous
layout (the switch is applied just after that key enters the system). Subsequent keys are correct.
This is inherent to the observe-then-switch approach.

## Rebuilding

Re-running `make app`/`make install` replaces the binary; macOS may ask you to re-grant Input
Monitoring because the signature changed.

## Development

```bash
make build   # compile
make test    # run unit tests (pure logic + read-only TIS integration)
```
