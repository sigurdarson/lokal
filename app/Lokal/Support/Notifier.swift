import Foundation
import UserNotifications

/// Posts "server stopped" notifications. Asks for permission the first time it is needed.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    enum Authorization {
        case unknown
        case allowed
        case denied
    }

    private(set) var authorization: Authorization = .unknown

    private var center: UNUserNotificationCenter { .current() }

    override init() {
        super.init()
        center.delegate = self
    }

    /// Reads the current setting without prompting.
    func refreshAuthorization() async -> Authorization {
        let settings = await center.notificationSettings()
        authorization =
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: .allowed
            case .denied: .denied
            default: .unknown
            }
        return authorization
    }

    /// Prompts once if the user has not decided yet.
    @discardableResult
    func requestAuthorization() async -> Authorization {
        guard await refreshAuthorization() == .unknown else { return authorization }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        authorization = granted ? .allowed : .denied
        return authorization
    }

    func postStopped(label: String, port: UInt16) {
        let content = UNMutableNotificationContent()
        content.title = "\(label) stopped"
        content.body = "Nothing is listening on port \(port) any more."
        content.sound = .default
        content.threadIdentifier = "stopped"
        let request = UNNotificationRequest(identifier: "stopped-\(port)-\(UUID())", content: content, trigger: nil)
        center.add(request)
    }

    // MARK: UNUserNotificationCenterDelegate

    /// A menu bar app counts as frontmost while its panel is open; show the banner anyway.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
