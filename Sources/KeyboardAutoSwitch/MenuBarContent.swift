import SwiftUI
import AppKit
import KeyboardAutoSwitchCore

struct MenuBarContent: View {
    @ObservedObject var state: AppState

    var body: some View {
        Text(state.statusLine)
        if let last = state.lastDeviceName {
            Text("Last keyboard: \(last)")
        }

        Divider()

        Toggle("Automatic Switching", isOn: $state.isEnabled)
            .disabled(state.permission != .granted)

        Divider()

        Button("Settings…") {
            openSettings()
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("Quit KeyboardAutoSwitch") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    /// Opens the Settings window. `SettingsLink` is unreliable inside a `.menu`-style
    /// `MenuBarExtra`, and because this is an accessory app (`LSUIElement`) macOS does
    /// not bring it to the front on its own — so we activate explicitly, then trigger
    /// the AppKit action the `Settings` scene installs on the responder chain.
    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }
}
