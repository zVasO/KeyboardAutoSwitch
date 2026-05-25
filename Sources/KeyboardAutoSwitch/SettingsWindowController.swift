import AppKit
import SwiftUI
import KeyboardAutoSwitchCore

/// Hosts the settings UI in a hand-managed AppKit window.
///
/// SwiftUI's `Settings` scene does not materialize its window in an accessory
/// (`LSUIElement`) menu-bar app — `showSettingsWindow:` is handled but no window
/// is ever created. We therefore drive an `NSWindow` directly, which reliably
/// appears and becomes key. The window is created once and reused.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    private init() {}

    func show(state: AppState) {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView(state: state))
            let win = NSWindow(contentViewController: hosting)
            win.title = "KeyboardAutoSwitch Settings"
            win.styleMask = [.titled, .closable, .miniaturizable]
            win.isReleasedWhenClosed = false   // reuse the same window across opens
            win.center()
            window = win
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
