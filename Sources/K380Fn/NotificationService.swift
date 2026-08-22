import AppKit
import UserNotifications

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    var onOpenSettings: (() -> Void)?

    private var lastNotified: ApplyStatus?
    private var firstRunGate = true

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func enableFailureNotifications() {
        firstRunGate = false
    }

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            if let error {
                NSLog("K380Fn: notification auth error %@", error.localizedDescription)
            } else {
                NSLog("K380Fn: notification auth granted=%d", granted)
            }
        }
    }

    func handle(status: ApplyStatus) {
        let previous = lastNotified
        lastNotified = status
        guard !firstRunGate else { return }
        guard NotificationPolicy.shouldNotify(to: status, from: previous) else { return }
        post(body: body(for: status), identifier: "k380.failure")
    }

    private func body(for status: ApplyStatus) -> String {
        switch status {
        case .permissionRequired: return L("notify.permission")
        case .writeFailed: return L("notify.writeFailed")
        case .waitingForDevice: return L("notify.waiting")
        case .retrying: return L("menu.status.retrying")
        case .applied: return L("menu.status.applied.on")
        }
    }

    private func post(body: String, identifier: String) {
        let content = UNMutableNotificationContent()
        content.title = AppConstants.displayName
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                NSLog("K380Fn: notification post error %@", error.localizedDescription)
            }
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        DispatchQueue.main.async { self.onOpenSettings?() }
        completionHandler()
    }
}
