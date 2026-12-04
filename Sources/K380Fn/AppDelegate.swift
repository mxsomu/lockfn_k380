import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hid = HIDService()
    private let notifications = NotificationService()
    private var statusItem: StatusItemController?
    private var settings: SettingsWindowController?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let settings = SettingsWindowController(hid: hid)
        self.settings = settings
        settings.onStatusItemPreferenceChanged = { [weak self] in
            self?.statusItem?.update(status: self?.hid.currentStatus() ?? .waitingForDevice)
        }

        notifications.onOpenSettings = { [weak self] in self?.openSettings() }

        let ui = StatusItemController(hid: hid, onSettings: { [weak self] in self?.openSettings() })
        statusItem = ui
        hid.onStatusChange = { [weak self] status in
            self?.statusItem?.update(status: status)
            self?.notifications.handle(status: status)
        }
        hid.start()
        if Preferences.shared.repromptInputMonitoring {
            Preferences.shared.repromptInputMonitoring = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.hid.reopenAfterPermissionReset()
            }
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(onWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.hid.applyNow(reason: "timer")
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }

        if Preferences.shared.didCompleteFirstRun {
            notifications.enableFailureNotifications()
        } else {
            showFirstRun()
        }
    }

    func openSettings() {
        settings?.showOptions()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard Preferences.shared.menuBarDisplay == .hidden else { return true }
        openSettings()
        return false
    }

    func showFirstRun() {
        hid.requestInputMonitoring()
        notifications.requestAuthorization()
        openSettings()
        guard let window = settings?.window else { return }
        let alert = NSAlert()
        alert.messageText = L("firstrun.title")
        alert.informativeText = L("firstrun.body")
        alert.addButton(withTitle: L("firstrun.ok"))
        alert.beginSheetModal(for: window) { [weak self] _ in
            Preferences.shared.didCompleteFirstRun = true
            self?.notifications.enableFailureNotifications()
        }
    }

    @objc private func onWake() {
        hid.applyNow(reason: "wake")
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        hid.stop()
    }
}
