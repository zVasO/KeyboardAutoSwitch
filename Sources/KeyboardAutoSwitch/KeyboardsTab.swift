import SwiftUI
import KeyboardAutoSwitchCore

struct KeyboardsTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if state.permission != .granted {
                Label("Input Monitoring permission is required to detect keyboards.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }

            if state.devices.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Keyboards Detected",
                    systemImage: "keyboard",
                    description: Text("Connect a keyboard, or grant Input Monitoring in the Permissions tab.")
                )
                Spacer()
            } else {
                Text("Choose the layout to activate for each keyboard. The currently active keyboard is marked green.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                Table(state.devices) {
                    TableColumn("Name") { device in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(state.lastDeviceID == device.id ? Color.green : Color.secondary.opacity(0.25))
                                .frame(width: 8, height: 8)
                            Text(device.productName)
                        }
                    }
                    TableColumn("Type") { device in
                        Text(device.isBuiltIn ? "Built-in" : "External")
                            .foregroundStyle(.secondary)
                    }
                    TableColumn("Layout") { device in
                        LayoutPicker(state: state, deviceID: device.id)
                    }
                }
            }
        }
        .padding()
    }
}

private struct LayoutPicker: View {
    @ObservedObject var state: AppState
    let deviceID: String

    var body: some View {
        Picker("", selection: binding) {
            Text("None").tag("")
            ForEach(state.availableLayouts) { layout in
                Text(layout.localizedName).tag(layout.id)
            }
        }
        .labelsHidden()
    }

    private var binding: Binding<String> {
        Binding(
            get: { state.layoutID(for: deviceID) ?? "" },
            set: { state.setLayout($0.isEmpty ? nil : $0, for: deviceID) }
        )
    }
}
