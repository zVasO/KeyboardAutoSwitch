import Foundation
import UserNotifications

/// Posts a brief notification when the layout switches. No-ops if there is no
/// bundle identifier (e.g. run as a bare binary outside the .app bundle).
public final class NotificationService {
    public init() {}

    public func requestAuthorization() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }

    public func notifySwitch(to layoutName: String) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = "Keyboard Layout"
        content.body = "Switched to \(layoutName)"
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
