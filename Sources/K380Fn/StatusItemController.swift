import AppKit

final class StatusItemController: NSObject {
    private let hid: HIDService
    private let onSettings: () -> Void
    private let item: NSStatusItem
    private var applyStatus: ApplyStatus = .waitingForDevice

    init(hid: HIDService, onSettings: @escaping () -> Void) {
        self.hid = hid
        self.onSettings = onSettings
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(languageChanged),
            name: Language.didChange,
            object: nil
        )
        refresh()
    }

    func update(status: ApplyStatus) {
        applyStatus = status
        refresh()
    }

    @objc private func languageChanged() {
        refresh()
    }

    private func refresh() {
        let display = Preferences.shared.menuBarDisplay
        let isVisible = display != .hidden
        if item.isVisible != isVisible {
            item.isVisible = isVisible
        }
        guard isVisible else { return }

        let kind = StatusPresentation.kind(
            status: applyStatus,
            fKeysPrimary: Preferences.shared.fKeysPrimary
        )
        if let button = item.button {
            button.image = StatusBarIcon.image(kind: kind, usesText: display == .text)
            button.imagePosition = .imageOnly
            button.toolTip = tooltip(kind: kind)
        }
        rebuildMenu(kind: kind)
    }

    private func tooltip(kind: StatusPresentation.Kind) -> String {
        let primary = L(StatusPresentation.primaryKey(kind))
        if let detail = StatusPresentation.detailKey(kind) {
            return primary + "\n" + L(detail)
        }
        return primary
    }

    private func rebuildMenu(kind: StatusPresentation.Kind) {
        let menu = NSMenu()
        menu.autoenablesItems = false

        addDisabled(menu, L(StatusPresentation.primaryKey(kind)), tooltip: tooltip(kind: kind))

        if applyStatus == .permissionRequired {
            addAction(menu, L("menu.inputMonitoring"), #selector(openInputMonitoring))
        }
        addAction(menu, L("menu.reapply"), #selector(reapplyNow))

        menu.addItem(.separator())

        let toggleTitle = Preferences.shared.fKeysPrimary ? L("menu.disable") : L("menu.enable")
        addAction(menu, toggleTitle, #selector(toggleFKeys))
        addAction(menu, L("menu.settings"), #selector(openSettings))
        addAction(menu, L("menu.quit"), #selector(quit), key: "q")

        item.menu = menu
    }

    private func addDisabled(_ menu: NSMenu, _ title: String, tooltip: String? = nil) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        item.toolTip = tooltip
        menu.addItem(item)
    }

    private func addAction(_ menu: NSMenu, _ title: String, _ sel: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        item.target = self
        item.isEnabled = true
        menu.addItem(item)
    }

    @objc private func toggleFKeys() {
        Preferences.shared.fKeysPrimary.toggle()
        hid.applyNow(reason: "menu-toggle")
        refresh()
    }

    @objc private func reapplyNow() {
        hid.applyNow(reason: "menu-reapply")
    }

    @objc private func openInputMonitoring() {
        hid.requestInputMonitoring()
        PrivacySettings.openInputMonitoring()
    }

    @objc private func openSettings() {
        onSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
