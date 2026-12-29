import AppKit
import UniformTypeIdentifiers

private final class SlotRowButton: NSControl {
    let iconView = NSImageView()
    let indexLabel = NSTextField(labelWithString: "")
    let titleLabel = NSTextField(labelWithString: "")

    var isSelected = false {
        didSet { updateAppearance() }
    }

    init(tag: Int, target: AnyObject?, action: Selector?) {
        super.init(frame: .zero)
        self.tag = tag
        self.target = target
        self.action = action
        wantsLayer = true
        layer?.cornerRadius = 9
        layer?.cornerCurve = .continuous

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        indexLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        indexLabel.stringValue = "\(tag + 1)"
        indexLabel.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)
        addSubview(indexLabel)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 9),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: indexLabel.leadingAnchor, constant: -6),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            indexLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            indexLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with shortcut: Shortcut, selected: Bool) {
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: selected ? .semibold : .regular)
        iconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: shortcut.kind), accessibilityDescription: shortcut.label)?
            .withSymbolConfiguration(config)
        titleLabel.stringValue = shortcut.isAssigned ? shortcut.label : "Empty"
        isSelected = selected
    }

    private func updateAppearance() {
        if isSelected {
            layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.15).cgColor
            iconView.contentTintColor = .controlAccentColor
            titleLabel.textColor = .labelColor
            titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
            indexLabel.textColor = .controlAccentColor
        } else {
            layer?.backgroundColor = NSColor.clear.cgColor
            iconView.contentTintColor = .secondaryLabelColor
            titleLabel.textColor = .labelColor
            titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .regular)
            indexLabel.textColor = .tertiaryLabelColor
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func mouseDown(with event: NSEvent) {
        sendAction(action, to: target)
    }
}

final class ShortcutEditorController: NSWindowController, NSWindowDelegate {
    private struct Choice {
        let kind: ShortcutKind
        let name: String
        let defaultLabel: String
        let hint: String
    }

    private static let choices: [Choice] = [
        Choice(kind: .folder, name: "Folder", defaultLabel: "Folder", hint: "Choose a folder to open in Finder."),
        Choice(kind: .app, name: "App", defaultLabel: "App", hint: "Choose an application (.app)."),
        Choice(kind: .web, name: "Web", defaultLabel: "Web", hint: "Enter a full https:// or http:// web address."),
        Choice(kind: .mute, name: "Mute", defaultLabel: "Mute", hint: "Toggle system audio."),
        Choice(kind: .playPause, name: "Play/Pause", defaultLabel: "Play/Pause", hint: "Play or pause the current media session.")
    ]

    private let store: ShortcutStore
    private let original: [Shortcut]
    private var items: [Shortcut]
    private var selected = 0
    private var loading = false

    private var slotRows: [SlotRowButton] = []
    private let previewIconWell = NSView()
    private let previewIconView = NSImageView()
    private let slotHeading = NSTextField(labelWithString: "")
    private let nameField = NSTextField()
    private let clearButton = NSButton(title: "Clear slot", target: nil, action: nil)
    private let actionPopup = NSPopUpButton()
    private let destinationLabel = NSTextField(labelWithString: "Destination")
    private let targetField = NSTextField()
    private let browseButton = NSButton(title: "Browse…", target: nil, action: nil)
    private let hintLabel = NSTextField(wrappingLabelWithString: "")

    var onSave: (([Shortcut]) -> Void)?
    var onClose: (() -> Void)?

    init(shortcuts: [Shortcut], store: ShortcutStore) {
        self.store = store
        self.original = shortcuts
        self.items = shortcuts

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 420),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "AltGlide Dashboard"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.center()
        window.isReleasedWhenClosed = false

        super.init(window: window)
        window.delegate = self
        buildUI()
        selectSlot(0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }

        // Vibrancy sidebar on the left (System Settings style).
        let sidebar = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 224, height: 420))
        sidebar.material = .sidebar
        sidebar.blendingMode = .behindWindow
        sidebar.state = .active
        content.addSubview(sidebar)

        let sidebarTitle = NSTextField(labelWithString: "AltGlide Dashboard")
        sidebarTitle.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
        sidebarTitle.textColor = .labelColor
        sidebarTitle.frame = NSRect(x: 20, y: 368, width: 184, height: 22)
        sidebar.addSubview(sidebarTitle)

        let sidebarCaption = NSTextField(labelWithString: "Top-edge shortcuts")
        sidebarCaption.font = NSFont.systemFont(ofSize: 11.5, weight: .regular)
        sidebarCaption.textColor = .secondaryLabelColor
        sidebarCaption.frame = NSRect(x: 20, y: 348, width: 184, height: 16)
        sidebar.addSubview(sidebarCaption)

        for i in 0..<5 {
            let row = SlotRowButton(tag: i, target: self, action: #selector(slotClicked(_:)))
            row.frame = NSRect(x: 12, y: 294 - i * 44, width: 200, height: 38)
            sidebar.addSubview(row)
            slotRows.append(row)
        }

        // Subtle vertical divider.
        let vLine = NSView(frame: NSRect(x: 224, y: 0, width: 1, height: 420))
        vLine.wantsLayer = true
        vLine.layer?.backgroundColor = NSColor.separatorColor.cgColor
        content.addSubview(vLine)

        // Right detail area with native window background.
        let detailBg = NSView(frame: NSRect(x: 225, y: 0, width: 435, height: 420))
        detailBg.wantsLayer = true
        detailBg.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        content.addSubview(detailBg)

        previewIconWell.wantsLayer = true
        previewIconWell.layer?.cornerRadius = 11
        previewIconWell.layer?.cornerCurve = .continuous
        previewIconWell.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor
        previewIconWell.frame = NSRect(x: 28, y: 344, width: 40, height: 40)
        previewIconView.imageScaling = .scaleProportionallyUpOrDown
        previewIconView.contentTintColor = .controlAccentColor
        previewIconView.frame = NSRect(x: 10, y: 10, width: 20, height: 20)
        previewIconWell.addSubview(previewIconView)
        detailBg.addSubview(previewIconWell)

        slotHeading.font = NSFont.systemFont(ofSize: 18, weight: .semibold)
        slotHeading.textColor = .labelColor
        slotHeading.frame = NSRect(x: 80, y: 356, width: 325, height: 24)
        detailBg.addSubview(slotHeading)

        let slotSub = NSTextField(labelWithString: "Choose an action or leave this slot empty.")
        slotSub.font = NSFont.systemFont(ofSize: 12)
        slotSub.textColor = .secondaryLabelColor
        slotSub.frame = NSRect(x: 80, y: 339, width: 325, height: 16)
        detailBg.addSubview(slotSub)

        // Grouped card container for form fields.
        let card = NSView(frame: NSRect(x: 28, y: 90, width: 379, height: 228))
        card.wantsLayer = true
        card.layer?.cornerRadius = 12
        card.layer?.cornerCurve = .continuous
        card.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        card.layer?.borderWidth = 0.5
        card.layer?.borderColor = NSColor.separatorColor.cgColor
        detailBg.addSubview(card)

        let nameLabel = NSTextField(labelWithString: "Label")
        nameLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        nameLabel.textColor = .secondaryLabelColor
        nameLabel.frame = NSRect(x: 18, y: 188, width: 343, height: 16)
        card.addSubview(nameLabel)

        nameField.frame = NSRect(x: 18, y: 158, width: 343, height: 25)
        nameField.bezelStyle = .roundedBezel
        nameField.font = NSFont.systemFont(ofSize: 13)
        nameField.placeholderString = "Short button name"
        NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)), name: NSControl.textDidChangeNotification, object: nameField)
        card.addSubview(nameField)

        let actionLabel = NSTextField(labelWithString: "Action")
        actionLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        actionLabel.textColor = .secondaryLabelColor
        actionLabel.frame = NSRect(x: 18, y: 126, width: 343, height: 16)
        card.addSubview(actionLabel)

        for choice in Self.choices {
            actionPopup.addItem(withTitle: choice.name)
        }
        actionPopup.frame = NSRect(x: 15, y: 96, width: 349, height: 26)
        actionPopup.target = self
        actionPopup.action = #selector(actionChanged)
        card.addSubview(actionPopup)

        destinationLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        destinationLabel.textColor = .secondaryLabelColor
        destinationLabel.frame = NSRect(x: 18, y: 66, width: 343, height: 16)
        card.addSubview(destinationLabel)

        targetField.frame = NSRect(x: 18, y: 36, width: 253, height: 25)
        targetField.bezelStyle = .roundedBezel
        targetField.font = NSFont.systemFont(ofSize: 13)
        NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)), name: NSControl.textDidChangeNotification, object: targetField)
        card.addSubview(targetField)

        browseButton.target = self
        browseButton.action = #selector(browseClicked)
        browseButton.bezelStyle = .rounded
        browseButton.frame = NSRect(x: 278, y: 33, width: 84, height: 30)
        card.addSubview(browseButton)

        hintLabel.textColor = .secondaryLabelColor
        hintLabel.font = NSFont.systemFont(ofSize: 11.5)
        hintLabel.frame = NSRect(x: 18, y: 8, width: 343, height: 22)
        card.addSubview(hintLabel)

        // Bottom footer bar.
        let hLine = NSView(frame: NSRect(x: 0, y: 64, width: 435, height: 1))
        hLine.wantsLayer = true
        hLine.layer?.backgroundColor = NSColor.separatorColor.cgColor
        detailBg.addSubview(hLine)

        let resetBtn = NSButton(title: "Reset strip", target: self, action: #selector(resetClicked))
        resetBtn.bezelStyle = .rounded
        resetBtn.frame = NSRect(x: 12, y: 17, width: 106, height: 30)
        sidebar.addSubview(resetBtn)
        clearButton.target = self
        clearButton.action = #selector(clearClicked)
        clearButton.bezelStyle = .rounded
        clearButton.frame = NSRect(x: 26, y: 17, width: 102, height: 30)
        detailBg.addSubview(clearButton)

        let cancelBtn = NSButton(title: "Cancel", target: self, action: #selector(cancelClicked))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: 214, y: 17, width: 84, height: 30)
        detailBg.addSubview(cancelBtn)

        let saveBtn = NSButton(title: "Save Changes", target: self, action: #selector(saveClicked))
        saveBtn.bezelStyle = .rounded
        saveBtn.bezelColor = .controlAccentColor
        saveBtn.keyEquivalent = "\r"
        saveBtn.frame = NSRect(x: 304, y: 17, width: 108, height: 30)
        detailBg.addSubview(saveBtn)
    }

    private func refreshSlots() {
        for i in 0..<5 {
            slotRows[i].configure(with: items[i], selected: i == selected)
        }
        let current = items[selected]
        let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        previewIconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: current.kind), accessibilityDescription: current.label)?
            .withSymbolConfiguration(config)
        slotHeading.stringValue = "Button \(selected + 1)"
    }

    private func selectSlot(_ slot: Int) {
        loading = true
        selected = slot
        let item = items[slot]
        nameField.isEnabled = item.isAssigned
        clearButton.isEnabled = item.isAssigned
        nameField.stringValue = item.label
        if let idx = Self.choices.firstIndex(where: { $0.kind == item.kind }) {
            actionPopup.selectItem(at: idx)
            hintLabel.stringValue = Self.choices[idx].hint
        } else {
            actionPopup.select(nil)
            hintLabel.stringValue = "This slot is empty. Pick an action to set it up."
        }
        targetField.stringValue = item.target

        let isWeb = item.kind == .web
        let isPath = item.kind == .app || item.kind == .folder
        destinationLabel.stringValue = isWeb ? "Website address" : "Destination"
        targetField.placeholderString = isWeb ? "https://example.com" : "Browse or enter a full path"
        targetField.frame.size.width = isWeb ? 343 : 253
        destinationLabel.isHidden = !(isWeb || isPath)
        targetField.isHidden = !(isWeb || isPath)
        browseButton.isHidden = !isPath
        hintLabel.frame = (isWeb || isPath)
            ? NSRect(x: 18, y: 8, width: 343, height: 22)
            : NSRect(x: 18, y: 40, width: 343, height: 40)
        refreshSlots()
        loading = false
    }

    @objc private func slotClicked(_ sender: NSControl) {
        selectSlot(sender.tag)
    }

    @objc private func textDidChange(_ notification: Notification) {
        applyEdits()
    }

    private func applyEdits() {
        guard !loading, items[selected].isAssigned else { return }
        let rawLabel = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        items[selected].label = String(rawLabel.prefix(Shortcut.maxLabel))
        items[selected].target = targetField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        refreshSlots()
    }

    @objc private func actionChanged() {
        guard !loading else { return }
        let idx = actionPopup.indexOfSelectedItem
        guard idx >= 0, idx < Self.choices.count else { return }
        let choice = Self.choices[idx]
        let oldLabel = items[selected].label
        let autoLabel = oldLabel.isEmpty || Self.choices.contains(where: { $0.defaultLabel == oldLabel })
        items[selected] = Shortcut(
            label: autoLabel ? choice.defaultLabel : oldLabel,
            kind: choice.kind,
            target: ""
        )
        selectSlot(selected)
    }

    @objc private func browseClicked() {
        let panel = NSOpenPanel()
        if items[selected].kind == .folder {
            panel.message = "Choose a folder"
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
        } else {
            panel.message = "Choose an application"
            panel.allowedContentTypes = [.applicationBundle]
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.treatsFilePackagesAsDirectories = false
        }
        panel.allowsMultipleSelection = false

        guard let window else { return }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, let url = panel.url else { return }
            self.targetField.stringValue = url.path
            if self.nameField.stringValue == "App" || self.nameField.stringValue == "Folder" {
                let candidate = self.items[self.selected].kind == .folder
                    ? url.lastPathComponent
                    : url.deletingPathExtension().lastPathComponent
                if !candidate.isEmpty && candidate.count <= Shortcut.maxLabel {
                    self.nameField.stringValue = candidate
                }
            }
            self.applyEdits()
        }
    }

    @objc private func resetClicked() {
        items = Shortcut.defaults()
        selectSlot(0)
    }

    @objc private func clearClicked() {
        items[selected] = .empty
        selectSlot(selected)
    }

    @objc private func cancelClicked() {
        close()
    }

    @objc private func saveClicked() {
        applyEdits()
        for i in 0..<items.count {
            if let error = items[i].error(checkExists: items[i] != original[i]) {
                selectSlot(i)
                let alert = NSAlert()
                alert.messageText = "Check button \(i + 1)"
                alert.informativeText = error
                alert.alertStyle = .warning
                if let window {
                    alert.beginSheetModal(for: window)
                } else {
                    alert.runModal()
                }
                return
            }
        }
        do {
            try store.save(items)
            onSave?(items)
            close()
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not save shortcuts"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .critical
            alert.runModal()
        }
    }

    func windowWillClose(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self)
        onClose?()
    }
}
