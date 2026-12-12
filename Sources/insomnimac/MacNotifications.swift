import Foundation
import InsomnimacCore
import UserNotifications

@MainActor
final class MacNotifications: NSObject, Notifications, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
        // A hold that arrives while macOS is still asking is not shown.
        center.requestAuthorization(options: [.alert]) { _, error in
            if let error {
                Self.log("Could not ask to notify: \(error)")
            }
        }
    }

    func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)) { error in
            if let error {
                Self.log("Could not post \"\(title)\": \(error)")
            }
        }
    }

    // Standard error is the launch agent's log file.
    private nonisolated static func log(_ message: String) {
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }

    // macOS keeps a notification out of sight while its app is frontmost,
    // which a menu bar app can be while its menu is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
