import AppKit
import CoreGraphics
import Foundation
import IOKit.hid

final class HIDService {
    var onStatusChange: ((ApplyStatus) -> Void)?

    private var manager: IOHIDManager?
    private var devices: [IOHIDDevice] = []
    private var retryWorkItem: DispatchWorkItem?
    private var retryIndex = 0
    private let backoff: [TimeInterval] = [0.4, 1.0, 2.0, 4.0]
    private let queue = DispatchQueue.main
    private var lastStatus: ApplyStatus = .waitingForDevice
    private var recentLogs: [String] = []
    private let logLimit = 40
    private var managerOpenResult: IOReturn = kIOReturnNotOpen

    func start() {
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = mgr
        // Vendor-only: Bluetooth K380 collections sometimes omit/vary ProductID
        // in IOKit. We filter K380 in isK380(_:).
        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: NSNumber(value: HIDReport.vendorID)
        ]
        IOHIDManagerSetDeviceMatching(mgr, matching as CFDictionary)

        let matchingCallback: IOHIDDeviceCallback = { context, _, _, device in
            guard let context else { return }
            let service = Unmanaged<HIDService>.fromOpaque(context).takeUnretainedValue()
            service.queue.async {
                service.log("logitech attached \(service.describe(device))")
                if service.isK380(device) {
                    service.applyWithBackoff(reason: "attach")
                }
            }
        }
        let removalCallback: IOHIDDeviceCallback = { context, _, _, device in
            guard let context else { return }
            let service = Unmanaged<HIDService>.fromOpaque(context).takeUnretainedValue()
            service.queue.async {
                service.devices.removeAll { CFEqual($0, device) }
                service.log("device removed \(service.describe(device))")
                if service.devices.isEmpty {
                    service.setStatus(.waitingForDevice)
                }
            }
        }

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, matchingCallback, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, removalCallback, ctx)
        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

        ensureManagerOpen()
        rescan(reason: "start")
        applyWithBackoff(reason: "start")
    }

    func applyNow(reason: String) {
        retryIndex = 0
        applyWithBackoff(reason: reason)
    }

    private func applyWithBackoff(reason: String) {
        retryWorkItem?.cancel()
        let result = tryApply(reason: reason)
        if result == .applied {
            retryIndex = 0
            setStatus(.applied)
            return
        }

        if result == .permissionRequired {
            retryIndex = 0
            setStatus(.permissionRequired)
            return
        }

        if retryIndex >= backoff.count {
            setStatus(devices.isEmpty ? .waitingForDevice : .writeFailed)
            return
        }

        setStatus(devices.isEmpty ? .waitingForDevice : .retrying)
        let delay = backoff[retryIndex]
        retryIndex += 1
        log(String(format: "retry in %.1fs (%@)", delay, reason))
        let work = DispatchWorkItem { [weak self] in
            self?.applyWithBackoff(reason: "retry")
        }
        retryWorkItem = work
        queue.asyncAfter(deadline: .now() + delay, execute: work)
    }

    @discardableResult
    private func tryApply(reason: String) -> ApplyStatus {
        ensureManagerOpen()
        rescan(reason: reason)
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        let cg = CGPreflightListenEventAccess()
        log("apply (\(reason)) checkAccess=\(access.rawValue) cgListen=\(cg) mgrOpen=0x\(String(managerOpenResult, radix: 16)) k380=\(devices.count)")

        if devices.isEmpty {
            log("no K380 interfaces (\(reason))")
            return .waitingForDevice
        }

        let wanted = Preferences.shared.fKeysPrimary
        var anySuccess = false
        var sawPermissionFailure = false
        for device in devices {
            let open = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
            if open != kIOReturnSuccess {
                log(String(format: "open failed %@ -> 0x%08x", describe(device), open))
                if isPermissionFailure(open) { sawPermissionFailure = true }
                continue
            }
            let payload = HIDReport.payload(fKeysPrimary: wanted)
            let first = write(device, payload: payload, includeReportID: true)
            if first == kIOReturnSuccess {
                anySuccess = true
                log("write OK (7-byte) \(describe(device)) mode=\(wanted ? "fkeys" : "media")")
                continue
            }
            if isPermissionFailure(first) { sawPermissionFailure = true }
            let second = write(device, payload: payload, includeReportID: false)
            if second == kIOReturnSuccess {
                anySuccess = true
                log("write OK (6-byte) \(describe(device)) mode=\(wanted ? "fkeys" : "media")")
            } else if isPermissionFailure(second) {
                sawPermissionFailure = true
            }
        }
        if anySuccess { return .applied }
        if sawPermissionFailure { return .permissionRequired }
        return .writeFailed
    }

    private func isPermissionFailure(_ result: IOReturn) -> Bool {
        result == kIOReturnNotPermitted || result == kIOReturnNotPrivileged
    }

    private func write(_ device: IOHIDDevice, payload: [UInt8], includeReportID: Bool) -> IOReturn {
        let bytes = includeReportID ? payload : Array(payload.dropFirst())
        let result = bytes.withUnsafeBufferPointer { buf -> IOReturn in
            guard let base = buf.baseAddress else { return kIOReturnError }
            return IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, HIDReport.reportID, base, buf.count)
        }
        log(String(
            format: "SetReport id=0x10 len=%d includeID=%d -> 0x%08x %@",
            bytes.count,
            includeReportID ? 1 : 0,
            result,
            describe(device)
        ))
        return result
    }

    private func rescan(reason: String) {
        guard let mgr = manager else { return }
        let found = copyDevices(from: mgr)
        var k380: [IOHIDDevice] = []
        var logitech: [String] = []
        for device in found {
            logitech.append(describe(device))
            if isK380(device), !k380.contains(where: { CFEqual($0, device) }) {
                k380.append(device)
            }
        }
        devices = k380
        log("rescan (\(reason)) logitech=\(found.count) k380=\(devices.count) [\(logitech.joined(separator: " | "))]")
    }

    private func copyDevices(from mgr: IOHIDManager) -> [IOHIDDevice] {
        guard let copied = IOHIDManagerCopyDevices(mgr) else { return [] }
        let cfset: CFSet
        if let set = copied as CFSet? {
            cfset = set
        } else {
            return []
        }
        let ns = cfset as NSSet
        var result: [IOHIDDevice] = []
        for case let device as IOHIDDevice in ns {
            result.append(device)
        }
        if result.isEmpty, ns.count > 0 {
            // Bridging sometimes yields opaque CFTypes instead of IOHIDDevice.
            ns.forEach { obj in
                let device = unsafeBitCast(obj as AnyObject, to: IOHIDDevice.self)
                result.append(device)
            }
        }
        return result
    }

    private func isK380(_ device: IOHIDDevice) -> Bool {
        let vid = intProperty(device, kIOHIDVendorIDKey) ?? -1
        guard vid == HIDReport.vendorID else { return false }
        let pid = intProperty(device, kIOHIDProductIDKey) ?? -1
        if HIDReport.productIDs.contains(pid) { return true }
        let name = stringProperty(device, kIOHIDProductKey) ?? ""
        return name.localizedCaseInsensitiveContains("K380")
    }

    private func intProperty(_ device: IOHIDDevice, _ key: String) -> Int? {
        guard let value = IOHIDDeviceGetProperty(device, key as CFString) else { return nil }
        if let n = value as? Int { return n }
        if let n = value as? NSNumber { return n.intValue }
        return nil
    }

    private func stringProperty(_ device: IOHIDDevice, _ key: String) -> String? {
        guard let value = IOHIDDeviceGetProperty(device, key as CFString) else { return nil }
        return value as? String ?? "\(value)"
    }

    private func describe(_ device: IOHIDDevice) -> String {
        let vid = intProperty(device, kIOHIDVendorIDKey).map { String(format: "%04X", $0) } ?? "?"
        let pid = intProperty(device, kIOHIDProductIDKey).map { String(format: "%04X", $0) } ?? "?"
        let name = stringProperty(device, kIOHIDProductKey) ?? "?"
        let transport = stringProperty(device, kIOHIDTransportKey) ?? "?"
        let usage = intProperty(device, kIOHIDPrimaryUsageKey) ?? -1
        let page = intProperty(device, kIOHIDPrimaryUsagePageKey) ?? -1
        return "\(vid):\(pid) \"\(name)\" \(transport) page=\(page) usage=\(usage)"
    }

    private func setStatus(_ status: ApplyStatus) {
        guard status != lastStatus else { return }
        lastStatus = status
        onStatusChange?(status)
    }

    func stop() {
        retryWorkItem?.cancel()
        retryWorkItem = nil
        if let mgr = manager {
            IOHIDManagerRegisterDeviceMatchingCallback(mgr, nil, nil)
            IOHIDManagerRegisterDeviceRemovalCallback(mgr, nil, nil)
            IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            _ = IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        manager = nil
        devices.removeAll()
        managerOpenResult = kIOReturnNotOpen
    }

    func currentStatus() -> ApplyStatus { lastStatus }

    func hasInputMonitoring() -> Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    func requestInputMonitoring() {
        promptForInputMonitoring(force: false)
    }

    /// Close and re-open HID so TCC shows Allow again after `tccutil reset`.
    /// A manager that already opened successfully will not prompt if we skip this.
    func reopenAfterPermissionReset() {
        if let mgr = manager {
            _ = IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
            log("IOHIDManagerClose after TCC reset")
        }
        managerOpenResult = kIOReturnNotOpen
        devices.removeAll()
        promptForInputMonitoring(force: true)
        ensureManagerOpen()
        applyNow(reason: "tcc-reset")
    }

    private func promptForInputMonitoring(force: Bool) {
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        let cg = CGPreflightListenEventAccess()
        log("IOHIDCheckAccess -> \(access.rawValue) CGPreflightListenEventAccess=\(cg) force=\(force)")
        if force || access != kIOHIDAccessTypeGranted || !cg {
            NSApp.activate(ignoringOtherApps: true)
            _ = CGRequestListenEventAccess()
            _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        }
    }

    /// After the user toggles TCC, the manager from a denied open stays dead until we open again.
    func ensureManagerOpen() {
        guard let mgr = manager else { return }
        if managerOpenResult == kIOReturnSuccess { return }
        promptForInputMonitoring(force: false)
        managerOpenResult = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        log(String(format: "IOHIDManagerOpen -> 0x%08x", managerOpenResult))
    }

    func diagnosticReport() -> String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let mode = Preferences.shared.fKeysPrimary ? "fkeys" : "media"
        let login = LoginItemService.isEnabled
        var lines = [
            "K380 Fn \(version)",
            "macOS \(os)",
            "status: \(String(describing: lastStatus))",
            "preference: \(mode)",
            "inputMonitoring: \(hasInputMonitoring())",
            "cgListen: \(CGPreflightListenEventAccess())",
            "managerOpen: \(String(format: "0x%08x", managerOpenResult))",
            "loginItem: \(login)",
            "devices: \(devices.count)",
            "knownPids: \(HIDReport.productIDs.map { String(format: "%04X", $0) }.joined(separator: ","))",
            "github: \(AppConstants.githubURL.absoluteString)",
            "--- logs ---"
        ]
        lines.append(contentsOf: recentLogs.suffix(40))
        return lines.joined(separator: "\n")
    }

    private func log(_ message: String) {
        NSLog("K380Fn: %@", message)
        recentLogs.append(message)
        if recentLogs.count > logLimit {
            recentLogs.removeFirst(recentLogs.count - logLimit)
        }
    }
}
