import SwiftUI
import KeyboardAutoSwitchCore

struct PermissionsTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text("Input Monitoring: \(statusText)")
                    .font(.headline)
            }

            Text("KeyboardAutoSwitch needs the Input Monitoring permission to detect which physical keyboard you are typing on. It only observes keystrokes to identify the device — it never records what you type.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Request Permission") { state.requestPermission() }
                Button("Open System Settings") { state.openInputMonitoringSettings() }
                Button("Re-check") { state.refreshPermission() }
            }

            Spacer()
        }
        .padding()
    }

    private var statusText: String {
        switch state.permission {
        case .granted: return "Granted"
        case .denied: return "Denied"
        case .unknown: return "Not determined"
        }
    }

    private var statusColor: Color {
        switch state.permission {
        case .granted: return .green
        case .denied: return .red
        case .unknown: return .orange
        }
    }
}
