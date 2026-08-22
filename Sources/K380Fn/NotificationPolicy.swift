enum NotificationPolicy {
    /// Failure toasts only on a real transition. Same status (e.g. 15s timer) is silent.
    static func shouldNotify(to status: ApplyStatus, from previous: ApplyStatus?) -> Bool {
        if status == previous { return false }
        switch status {
        case .permissionRequired, .writeFailed:
            return true
        case .waitingForDevice:
            return previous == .applied || previous == .retrying
        case .applied, .retrying:
            return false
        }
    }
}
