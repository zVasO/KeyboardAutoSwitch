import Foundation

/// The runtime engine: listens to keyboard activity and applies layout switches.
/// State-free decisions are delegated to `SwitchDecision`; mapping lookups are
/// delegated to the injected `layoutProvider` closure.
public final class SwitchCoordinator {
    /// Master gate: when false, no switching occurs (monitoring may still run for status).
    public var isEnabled = false
    public var showNotifications = true

    /// Resolves the configured layout ID for a given device ID (from the store).
    public var layoutProvider: (String) -> String? = { _ in nil }

    public var onDevicesChanged: ([KeyboardDevice]) -> Void = { _ in }
    public var onDeviceActivity: (KeyboardDevice) -> Void = { _ in }
    public var onLayoutChanged: (String?) -> Void = { _ in }

    private let monitor = KeyboardMonitor()
    private let inputSource: InputSourceManaging
    private let notifier: NotificationService

    public init(inputSource: InputSourceManaging, notifier: NotificationService = NotificationService()) {
        self.inputSource = inputSource
        self.notifier = notifier
        monitor.onDevicesChanged = { [weak self] devices in self?.onDevicesChanged(devices) }
        monitor.onDeviceTyped = { [weak self] device in self?.handleTyping(device) }
    }

    public func permissionState() -> PermissionState { monitor.permissionState() }

    @discardableResult
    public func requestPermission() -> Bool { monitor.requestPermission() }

    public func connectedDevices() -> [KeyboardDevice] { monitor.connectedDevices }

    public func start() { monitor.start() }
    public func stop() { monitor.stop() }

    private func handleTyping(_ device: KeyboardDevice) {
        onDeviceActivity(device)
        let current = inputSource.currentLayoutID()
        guard let target = SwitchDecision.resolve(
            deviceID: device.id,
            currentLayoutID: current,
            layoutID: layoutProvider(device.id),
            isEnabled: isEnabled
        ) else { return }

        if inputSource.select(layoutID: target) {
            onLayoutChanged(inputSource.currentLayoutID())
            if showNotifications {
                let name = inputSource.availableLayouts().first(where: { $0.id == target })?.localizedName ?? target
                notifier.notifySwitch(to: name)
            }
        }
    }
}
