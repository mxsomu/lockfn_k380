import AppKit

enum PrivacySettings {
    static var bundleID: String {
        Bundle.main.bundleIdentifier ?? "com.github.cobalto.k380fn"
    }

    static func openInputMonitoring() {
        let urls = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ListenEvent",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        ]
        for string in urls {
            if let url = URL(string: string), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    /// Drops this app's Input Monitoring TCC row so the next `IOHIDRequestAccess` can prompt again.
    @discardableResult
    static func resetListenEvent() -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", "ListenEvent", bundleID]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            NSLog("K380Fn: tccutil reset ListenEvent -> %d", process.terminationStatus)
            return process.terminationStatus
        } catch {
            NSLog("K380Fn: tccutil failed %@", error.localizedDescription)
            return -1
        }
    }

    /// TCC decisions are cached in-process. After a reset the app must relaunch or Allow never appears.
    static func relaunch() {
        let path = Bundle.main.bundlePath
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-n", path]
        do {
            try task.run()
            task.waitUntilExit()
        } catch {
            NSLog("K380Fn: relaunch failed %@", error.localizedDescription)
        }
        NSApp.terminate(nil)
    }
}
