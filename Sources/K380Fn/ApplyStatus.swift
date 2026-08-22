enum ApplyStatus: Equatable {
    case applied
    case waitingForDevice
    case permissionRequired
    case writeFailed
    case retrying
}
