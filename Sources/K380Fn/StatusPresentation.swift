enum StatusPresentation {
    enum Kind: Equatable {
        case appliedOn
        case appliedOff
        case waiting
        case permission
        case writeFailed
        case retrying
    }

    static func kind(status: ApplyStatus, fKeysPrimary: Bool) -> Kind {
        switch status {
        case .applied:
            return fKeysPrimary ? .appliedOn : .appliedOff
        case .waitingForDevice:
            return .waiting
        case .permissionRequired:
            return .permission
        case .writeFailed:
            return .writeFailed
        case .retrying:
            return .retrying
        }
    }

    static func primaryKey(_ kind: Kind) -> String {
        switch kind {
        case .appliedOn: return "menu.status.applied.on"
        case .appliedOff: return "menu.status.applied.off"
        case .waiting: return "menu.status.waiting"
        case .permission: return "menu.status.permission"
        case .writeFailed: return "menu.status.writeFailed"
        case .retrying: return "menu.status.retrying"
        }
    }

    static func detailKey(_ kind: Kind) -> String? {
        switch kind {
        case .waiting: return "menu.status.waiting.detail"
        case .permission: return "menu.status.permission.detail"
        case .writeFailed: return "menu.status.writeFailed.detail"
        case .retrying: return "menu.status.retrying.detail"
        case .appliedOn, .appliedOff:
            return nil
        }
    }

    static func barTextKey(_ kind: Kind) -> String {
        switch kind {
        case .appliedOn: return "status.text.on"
        case .appliedOff: return "status.text.off"
        case .waiting: return "status.text.none"
        case .permission, .writeFailed: return "status.text.error"
        case .retrying: return "status.text.retry"
        }
    }

    static func glyphName(_ kind: Kind) -> String {
        switch kind {
        case .appliedOn: return "filled"
        case .appliedOff: return "hollow"
        case .waiting: return "x"
        case .permission: return "lock"
        case .writeFailed: return "warn"
        case .retrying: return "ellipsis"
        }
    }
}
