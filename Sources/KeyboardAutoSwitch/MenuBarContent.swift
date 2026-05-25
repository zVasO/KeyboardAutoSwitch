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
            SettingsWindowController.shared.show(state: state)
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("Quit KeyboardAutoSwitch") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
