import Foundation
import Combine
import AppKit
import Carbon

/// Bridges the engine (SwitchCoordinator) and persistence (MappingStore) to SwiftUI.
public final class AppState: ObservableObject {
    // Published UI state
    @Published public private(set) var devices: [KeyboardDevice] = []
    @Published public private(set) var availableLayouts: [KeyboardLayout] = []
    @Published public private(set) var currentLayoutID: String?
    @Published public private(set) var lastDeviceID: String?
    @Published public private(set) var lastDeviceName: String?
    @Published public private(set) var permission: PermissionState = .unknown

    /// Live master toggle (menu bar). Initialized from `preferences.startMonitoringOnLaunch`.
    @Published public var isEnabled: Bool = false {
        didSet { coordinator.isEnabled = isEnabled }
    }

    @Published public private(set) var preferences: Preferences

    private let store: MappingStore
    private let inputSource: InputSourceManaging
    private let coordinator: SwitchCoordinator
    private let notifier = NotificationService()
    private var inputSourceObserver: NSObjectProtocol?

    deinit {
        if let token = inputSourceObserver {
            DistributedNotificationCenter.default().removeObserver(token)
        }
    }

    public init(store: MappingStore = MappingStore(),
                inputSource: InputSourceManaging = InputSourceManager()) {
        self.store = store
        self.inputSource = inputSource
        self.preferences = store.loadPreferences()
        self.coordinator = SwitchCoordinator(inputSource: inputSource)
        bootstrap()
    }

    // MARK: Bootstrap

    private func bootstrap() {
        availableLayouts = inputSource.availableLayouts()
        currentLayoutID = inputSource.currentLayoutID()
        permission = coordinator.permissionState()

        coordinator.showNotifications = preferences.showNotifications
        coordinator.layoutProvider = { [weak self] id in self?.store.layoutID(for: id) }
        coordinator.onDevicesChanged = { [weak self] devices in self?.handleDevices(devices) }
        coordinator.onDeviceActivity = { [weak self] device in
            self?.lastDeviceID = device.id
            self?.lastDeviceName = device.productName
        }
        coordinator.onLayoutChanged = { [weak self] id in self?.currentLayoutID = id }

        // Observe external input-source changes (e.g. ⌃Space, system menu)
        // so statusLine stays accurate even when this app didn't trigger the switch.
        inputSourceObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.currentLayoutID = self?.inputSource.currentLayoutID()
        }

        // Keep the persisted launchAtLogin flag in sync with the real system status.
        preferences.launchAtLogin = LoginItemManager.isEnabled

        if preferences.showNotifications {
            notifier.requestAuthorization()
        }

        if permission == .granted {
            coordinator.start()
        }
        // Triggers didSet → coordinator.isEnabled
        isEnabled = preferences.startMonitoringOnLaunch
    }

    // MARK: Device discovery + default seeding

    private func handleDevices(_ discovered: [KeyboardDevice]) {
        for device in discovered where !store.hasMapping(for: device.id) {
            let defaultLayout = DefaultMappingResolver.defaultLayoutID(
                isBuiltIn: device.isBuiltIn, available: availableLayouts)
            store.upsert(DeviceMapping(
                deviceID: device.id,
                deviceName: device.productName,
                vendorID: device.vendorID,
                productID: device.productID,
                isBuiltIn: device.isBuiltIn,
                layoutID: defaultLayout))
        }
        devices = discovered
    }

    // MARK: Mapping actions (used by the Keyboards tab)

    public func layoutID(for deviceID: String) -> String? {
        store.layoutID(for: deviceID)
    }

    public func mappedLayoutMissing(for deviceID: String) -> Bool {
        LayoutAvailability.isMissing(layoutID: store.layoutID(for: deviceID), in: availableLayouts)
    }

    public func setLayout(_ layoutID: String?, for deviceID: String) {
        store.setLayout(layoutID, for: deviceID)
        objectWillChange.send()
    }

    // MARK: Preference actions (used by the General tab)

    public func setStartMonitoringOnLaunch(_ value: Bool) {
        preferences.startMonitoringOnLaunch = value
        store.savePreferences(preferences)
    }

    public func setShowNotifications(_ value: Bool) {
        preferences.showNotifications = value
        store.savePreferences(preferences)
        coordinator.showNotifications = value
        if value { notifier.requestAuthorization() }
    }

    public func setLaunchAtLogin(_ value: Bool) {
        if LoginItemManager.setEnabled(value) {
            preferences.launchAtLogin = value
            store.savePreferences(preferences)
        } else {
            // Re-sync with reality if the system call failed.
            preferences.launchAtLogin = LoginItemManager.isEnabled
        }
    }

    // MARK: Permission actions (used by the Permissions tab)

    public func refreshPermission() {
        permission = coordinator.permissionState()
        if permission == .granted { coordinator.start() }
    }

    public func requestPermission() {
        _ = coordinator.requestPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.refreshPermission()
        }
    }

    public func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Menu-bar helpers

    public var statusLine: String {
        guard permission == .granted else { return "Input Monitoring not granted" }
        let name = availableLayouts.first(where: { $0.id == currentLayoutID })?.localizedName
        return "Current: \(name ?? "Unknown")"
    }

    public var menuBarSymbolName: String {
        switch permission {
        case .granted: return isEnabled ? "keyboard.fill" : "keyboard"
        default: return "exclamationmark.triangle.fill"
        }
    }
}
