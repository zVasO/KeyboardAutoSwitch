import SwiftUI
import KeyboardAutoSwitchCore

struct SettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        TabView {
            KeyboardsTab(state: state)
                .tabItem { Label("Keyboards", systemImage: "keyboard") }
            GeneralTab(state: state)
                .tabItem { Label("General", systemImage: "gearshape") }
            PermissionsTab(state: state)
                .tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .frame(width: 580, height: 440)
    }
}
