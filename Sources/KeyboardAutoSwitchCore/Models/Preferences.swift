import Foundation

/// User preferences (persisted). `isEnabled` is intentionally NOT here:
/// it is a runtime state initialized from `startMonitoringOnLaunch`.
public struct Preferences: Codable, Equatable {
    public var startMonitoringOnLaunch: Bool
    public var launchAtLogin: Bool
    public var showNotifications: Bool

    public init(startMonitoringOnLaunch: Bool = true,
                launchAtLogin: Bool = false,
                showNotifications: Bool = true) {
        self.startMonitoringOnLaunch = startMonitoringOnLaunch
        self.launchAtLogin = launchAtLogin
        self.showNotifications = showNotifications
    }
}
