import SwiftUI
import KeyboardAutoSwitchCore

struct GeneralTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        Form {
            Toggle("Launch at login", isOn: Binding(
                get: { state.preferences.launchAtLogin },
                set: { state.setLaunchAtLogin($0) }))

            Toggle("Start monitoring on launch", isOn: Binding(
                get: { state.preferences.startMonitoringOnLaunch },
                set: { state.setStartMonitoringOnLaunch($0) }))

            Toggle("Show notifications on switch", isOn: Binding(
                get: { state.preferences.showNotifications },
                set: { state.setShowNotifications($0) }))
        }
        .formStyle(.grouped)
        .padding()
    }
}
