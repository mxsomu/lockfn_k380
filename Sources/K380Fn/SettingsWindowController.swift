import AppKit

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let hid: HIDService
    var onStatusItemPreferenceChanged: (() -> Void)?

    private var tabView: NSTabView!
    private var copiedLabel: NSTextField?
    private var glyphRadio: NSButton?
    private var textRadio: NSButton?
    private var hiddenRadio: NSButton?
    private var allowAutoCenter = true
    private var ignoreMove = false

    init(hid: HIDService) {
        self.hid = hid
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 520),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L("settings.title")
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(rebuild),
            name: Language.didChange,
            object: nil
        )
        rebuild()
        centerIfNeeded()
    }

    required init?(coder: NSCoder) { nil }

    func showOptions() {
        NSApp.activate(ignoringOtherApps: true)
        window?.title = L("settings.title")
        centerIfNeeded()
        window?.makeKeyAndOrderFront(nil)
        tabView.selectTabViewItem(at: 0)
    }

    func windowDidMove(_ notification: Notification) {
        if !ignoreMove { allowAutoCenter = false }
    }

    private func centerIfNeeded() {
        guard allowAutoCenter, let window else { return }
        ignoreMove = true
        window.center()
        ignoreMove = false
    }

    @objc private func rebuild() {
        guard let window else { return }
        window.title = L("settings.title")
        let tabs = NSTabView()
        tabs.translatesAutoresizingMaskIntoConstraints = false
        let options = NSTabViewItem(identifier: "options")
        options.label = L("settings.tab.options")
        options.view = makeOptions()
        let about = NSTabViewItem(identifier: "about")
        about.label = L("settings.tab.about")
        about.view = makeAbout()
        tabs.addTabViewItem(options)
        tabs.addTabViewItem(about)
        tabView = tabs

        let container = NSView()
        container.addSubview(tabs)
        NSLayoutConstraint.activate([
            tabs.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            tabs.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
            tabs.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            tabs.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8)
        ])
        window.contentView = container
    }

    private let contentWidth: CGFloat = 468

    private func makeOptions() -> NSView {
        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 20
        root.translatesAutoresizingMaskIntoConstraints = false

        let fkeys = NSButton(checkboxWithTitle: L("settings.fkeys"), target: self, action: #selector(toggleFKeys))
        fkeys.state = Preferences.shared.fKeysPrimary ? .on : .off
        root.addArrangedSubview(section(L("settings.group.keyboard"), [
            fkeys,
            caption(L("settings.fkeys.help.on")),
            caption(L("settings.fkeys.help.off")),
            caption(L("settings.fkeys.help.persist"))
        ]))

        let login = NSButton(checkboxWithTitle: L("settings.login"), target: self, action: #selector(toggleLogin))
        login.state = LoginItemService.isEnabled ? .on : .off

        let lang = NSPopUpButton()
        lang.addItem(withTitle: L("settings.language.system"))
        lang.addItem(withTitle: L("settings.language.en"))
        lang.addItem(withTitle: L("settings.language.zhHans"))
        switch Preferences.shared.languageOverride {
        case .system: lang.selectItem(at: 0)
        case .en: lang.selectItem(at: 1)
        case .zhHans: lang.selectItem(at: 2)
        }
        lang.target = self
        lang.action = #selector(languagePicked(_:))

        let glyph = NSButton(radioButtonWithTitle: L("settings.status.glyph"), target: self, action: #selector(chooseGlyph))
        let text = NSButton(radioButtonWithTitle: L("settings.status.text"), target: self, action: #selector(chooseText))
        let hidden = NSButton(radioButtonWithTitle: L("settings.status.hidden"), target: self, action: #selector(chooseHidden))
        glyph.allowsMixedState = false
        text.allowsMixedState = false
        hidden.allowsMixedState = false
        hidden.toolTip = L("settings.status.hidden.help")
        glyphRadio = glyph
        textRadio = text
        hiddenRadio = hidden
        syncStatusRadios()
        let radios = row([glyph, text, hidden], spacing: 16)

        root.addArrangedSubview(section(L("settings.group.general"), [
            login,
            labeledRow(L("settings.language"), lang),
            labeledRow(L("settings.statusItem"), radios)
        ], spacing: 12))

        let reapply = roundedButton(L("settings.reapply"), #selector(reapplyNow))
        let copy = roundedButton(L("settings.copyReport"), #selector(copyReport))
        let copied = NSTextField(labelWithString: "")
        copied.textColor = .secondaryLabelColor
        copied.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        copiedLabel = copied
        root.addArrangedSubview(section(L("settings.group.actions"), [
            row([reapply, copy], spacing: 10),
            copied
        ]))

        let privacy = roundedButton(L("settings.inputMonitoring"), #selector(openInputMonitoring))
        let reset = roundedButton(L("settings.resetTCC"), #selector(resetTCC))
        root.addArrangedSubview(section(L("settings.group.privacy"), [
            privacy,
            reset,
            caption(L("settings.resetTCC.help"))
        ]))

        let wrap = NSView()
        wrap.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 16),
            root.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 18),
            root.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -18),
            root.bottomAnchor.constraint(lessThanOrEqualTo: wrap.bottomAnchor, constant: -16),
            root.widthAnchor.constraint(equalToConstant: contentWidth)
        ])
        return wrap
    }

    private func makeAbout() -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        let icon = NSImageView()
        icon.image = NSApp.applicationIconImage
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 96),
            icon.heightAnchor.constraint(equalToConstant: 96)
        ])
        stack.addArrangedSubview(icon)

        let title = NSTextField(labelWithString: AppConstants.displayName)
        title.font = .systemFont(ofSize: 20, weight: .semibold)
        title.alignment = .center
        stack.addArrangedSubview(title)

        let body = wrappingLabel(L("about.body"), width: 400)
        body.alignment = .center
        stack.addArrangedSubview(body)
        let credits = wrappingLabel(L("about.credits"), width: 400)
        credits.alignment = .center
        stack.addArrangedSubview(credits)
        let github = NSButton(title: L("about.github"), target: self, action: #selector(openGitHub))
        github.bezelStyle = .rounded
        stack.addArrangedSubview(github)

        let wrap = NSView()
        wrap.autoresizingMask = [.width, .height]
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: wrap.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: wrap.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: wrap.trailingAnchor, constant: -24),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 440)
        ])
        return wrap
    }

    private func section(_ title: String, _ views: [NSView], spacing: CGFloat = 6) -> NSStackView {
        let inner = NSStackView(views: views)
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = spacing
        inner.translatesAutoresizingMaskIntoConstraints = false
        inner.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true

        let header = NSTextField(labelWithString: title)
        header.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        header.textColor = .secondaryLabelColor

        let block = NSStackView(views: [header, inner])
        block.orientation = .vertical
        block.alignment = .leading
        block.spacing = 8
        return block
    }

    private func row(_ views: [NSView], spacing: CGFloat) -> NSStackView {
        let r = NSStackView(views: views)
        r.orientation = .horizontal
        r.alignment = .centerY
        r.spacing = spacing
        return r
    }

    private func labeledRow(_ title: String, _ control: NSView) -> NSStackView {
        let name = NSTextField(labelWithString: title)
        name.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        return row([name, control], spacing: 12)
    }

    private func roundedButton(_ title: String, _ sel: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: sel)
        b.bezelStyle = .rounded
        return b
    }

    private func caption(_ text: String) -> NSTextField {
        let f = NSTextField(wrappingLabelWithString: text)
        f.textColor = .secondaryLabelColor
        f.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        f.preferredMaxLayoutWidth = contentWidth
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return f
    }

    private func wrappingLabel(_ text: String, width: CGFloat = 450) -> NSTextField {
        let f = NSTextField(wrappingLabelWithString: text)
        f.preferredMaxLayoutWidth = width
        return f
    }

    @objc private func toggleFKeys(_ sender: NSButton) {
        Preferences.shared.fKeysPrimary = sender.state == .on
        hid.applyNow(reason: "settings-toggle")
        onStatusItemPreferenceChanged?()
    }

    @objc private func toggleLogin(_ sender: NSButton) {
        _ = LoginItemService.setEnabled(sender.state == .on)
        sender.state = LoginItemService.isEnabled ? .on : .off
    }

    @objc private func chooseGlyph() {
        setMenuBarDisplay(.glyph)
    }

    @objc private func chooseText() {
        setMenuBarDisplay(.text)
    }

    @objc private func chooseHidden() {
        setMenuBarDisplay(.hidden)
    }

    private func setMenuBarDisplay(_ display: MenuBarDisplay) {
        Preferences.shared.menuBarDisplay = display
        syncStatusRadios()
        onStatusItemPreferenceChanged?()
    }

    private func syncStatusRadios() {
        let display = Preferences.shared.menuBarDisplay
        glyphRadio?.state = display == .glyph ? .on : .off
        textRadio?.state = display == .text ? .on : .off
        hiddenRadio?.state = display == .hidden ? .on : .off
    }

    @objc private func languagePicked(_ sender: NSPopUpButton) {
        let pref: LanguagePreference
        switch sender.indexOfSelectedItem {
        case 1: pref = .en
        case 2: pref = .zhHans
        default: pref = .system
        }
        Language.apply(pref)
    }

    @objc private func copyReport() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(hid.diagnosticReport(), forType: .string)
        copiedLabel?.stringValue = L("settings.reportCopied")
    }

    @objc private func openInputMonitoring() {
        hid.requestInputMonitoring()
        PrivacySettings.openInputMonitoring()
    }

    @objc private func resetTCC() {
        let alert = NSAlert()
        alert.messageText = L("settings.resetTCC.done.title")
        alert.informativeText = L("settings.resetTCC.done.body")
        alert.addButton(withTitle: L("settings.resetTCC.done.ok"))
        alert.addButton(withTitle: L("settings.resetTCC.done.cancel"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Preferences.shared.repromptInputMonitoring = true
        UserDefaults.standard.synchronize()
        _ = PrivacySettings.resetListenEvent()
        PrivacySettings.relaunch()
    }

    @objc private func reapplyNow() {
        hid.applyNow(reason: "settings-reapply")
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(AppConstants.githubURL)
    }
}
