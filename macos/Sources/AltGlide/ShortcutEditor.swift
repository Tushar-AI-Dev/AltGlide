import AppKit
import UniformTypeIdentifiers

private enum StudioColor {
    static let base = NSColor(srgbRed: 0.067, green: 0.082, blue: 0.118, alpha: 1)
    static let card = NSColor(srgbRed: 0.102, green: 0.125, blue: 0.173, alpha: 1)
    static let border = NSColor(srgbRed: 0.188, green: 0.231, blue: 0.302, alpha: 1)
    static let accent = NSColor(srgbRed: 0.51, green: 0.71, blue: 1, alpha: 1)
    static let muted = NSColor(srgbRed: 0.65, green: 0.70, blue: 0.78, alpha: 1)
}

private final class SlotRowButton: NSControl {
    private let iconView = NSImageView()
    private let indexLabel = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private var assigned = false
    var isSelected = false { didSet { updateAppearance() } }

    init(tag: Int, target: AnyObject?, action: Selector?) {
        super.init(frame: .zero)
        self.tag = tag
        self.target = target
        self.action = action
        wantsLayer = true
        layer?.cornerRadius = 13
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.frame = NSRect(x: 0, y: 33, width: 24, height: 24)
        indexLabel.font = .monospacedDigitSystemFont(ofSize: 10, weight: .medium)
        indexLabel.frame = NSRect(x: 11, y: 64, width: 28, height: 15)
        indexLabel.stringValue = String(format: "%02d", tag + 1)
        titleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        titleLabel.alignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        addSubview(iconView)
        addSubview(indexLabel)
        addSubview(titleLabel)
        setAccessibilityRole(.button)
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        iconView.frame.origin.x = bounds.midX - 12
        titleLabel.frame = NSRect(x: 7, y: 10, width: bounds.width - 14, height: 18)
    }

    func configure(with shortcut: Shortcut, selected: Bool) {
        assigned = shortcut.isAssigned
        iconView.frame.origin.x = bounds.midX - 12
        titleLabel.frame = NSRect(x: 7, y: 10, width: bounds.width - 14, height: 18)
        let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        iconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: shortcut.kind), accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        titleLabel.stringValue = assigned ? shortcut.label : "Empty"
        setAccessibilityLabel("Slot \(tag + 1), \(titleLabel.stringValue)")
        isSelected = selected
    }

    private func updateAppearance() {
        layer?.backgroundColor = (isSelected
            ? NSColor(srgbRed: 0.15, green: 0.27, blue: 0.44, alpha: 1)
            : assigned ? StudioColor.card : StudioColor.base).cgColor
        layer?.borderColor = (isSelected ? StudioColor.accent : StudioColor.border).cgColor
        iconView.contentTintColor = isSelected ? StudioColor.accent : StudioColor.muted
        indexLabel.textColor = isSelected ? StudioColor.accent : StudioColor.muted
        titleLabel.textColor = assigned || isSelected ? .white : StudioColor.muted
    }

    override var acceptsFirstResponder: Bool { true }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        sendAction(action, to: target)
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49 || event.keyCode == 36 { sendAction(action, to: target) }
        else { super.keyDown(with: event) }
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
            contentRect: NSRect(x: 0, y: 0, width: 740, height: 560),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "AltGlide Dashboard"
        window.appearance = NSAppearance(named: .darkAqua)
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
        content.wantsLayer = true
        content.layer?.backgroundColor = StudioColor.base.cgColor

        func label(_ text: String, _ frame: NSRect, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) {
            let field = NSTextField(labelWithString: text)
            field.frame = frame
            field.font = .systemFont(ofSize: size, weight: weight)
            field.textColor = color
            content.addSubview(field)
        }
        label("ALTGLIDE  /  DASHBOARD", NSRect(x: 30, y: 500, width: 340, height: 17), 11, .semibold, StudioColor.accent)
        label("Shortcut studio", NSRect(x: 30, y: 460, width: 440, height: 37), 27, .bold, .white)
        label("STRIP PREVIEW", NSRect(x: 30, y: 429, width: 220, height: 17), 11, .semibold, StudioColor.accent)
        label("Select a slot to edit its action.", NSRect(x: 385, y: 429, width: 325, height: 17), 12, .regular, StudioColor.muted)

        for i in 0..<5 {
            let row = SlotRowButton(tag: i, target: self, action: #selector(slotClicked(_:)))
            row.frame = NSRect(x: 30 + i * 138, y: 332, width: 128, height: 88)
            content.addSubview(row)
            slotRows.append(row)
        }

        let card = NSView(frame: NSRect(x: 30, y: 80, width: 680, height: 230))
        card.wantsLayer = true
        card.layer?.cornerRadius = 16
        card.layer?.cornerCurve = .continuous
        card.layer?.backgroundColor = StudioColor.card.cgColor
        card.layer?.borderColor = StudioColor.border.cgColor
        card.layer?.borderWidth = 1
        content.addSubview(card)

        previewIconWell.wantsLayer = true
        previewIconWell.layer?.cornerRadius = 10
        previewIconWell.layer?.cornerCurve = .continuous
        previewIconWell.layer?.backgroundColor = StudioColor.border.cgColor
        previewIconWell.frame = NSRect(x: 18, y: 180, width: 32, height: 32)
        previewIconView.imageScaling = .scaleProportionallyUpOrDown
        previewIconView.contentTintColor = StudioColor.accent
        previewIconView.frame = NSRect(x: 7, y: 7, width: 18, height: 18)
        previewIconWell.addSubview(previewIconView)
        card.addSubview(previewIconWell)
        slotHeading.font = .systemFont(ofSize: 17, weight: .semibold)
        slotHeading.textColor = .white
        slotHeading.frame = NSRect(x: 60, y: 184, width: 550, height: 24)
        card.addSubview(slotHeading)

        func fieldLabel(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
            let field = NSTextField(labelWithString: text)
            field.font = .systemFont(ofSize: 12, weight: .medium)
            field.textColor = StudioColor.muted
            field.frame = NSRect(x: x, y: y, width: width, height: 17)
            card.addSubview(field)
        }
        fieldLabel("Action", 18, 151, 310)
        fieldLabel("Button name", 350, 151, 310)
        for choice in Self.choices { actionPopup.addItem(withTitle: choice.name) }
        actionPopup.frame = NSRect(x: 15, y: 119, width: 315, height: 27)
        actionPopup.target = self
        actionPopup.action = #selector(actionChanged)
        card.addSubview(actionPopup)
        nameField.frame = NSRect(x: 350, y: 119, width: 312, height: 27)
        nameField.bezelStyle = .roundedBezel
        nameField.font = .systemFont(ofSize: 13)
        nameField.placeholderString = "Short button name"
        NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)), name: NSControl.textDidChangeNotification, object: nameField)
        card.addSubview(nameField)

        destinationLabel.font = .systemFont(ofSize: 12, weight: .medium)
        destinationLabel.textColor = StudioColor.muted
        destinationLabel.frame = NSRect(x: 18, y: 90, width: 640, height: 17)
        card.addSubview(destinationLabel)
        targetField.frame = NSRect(x: 18, y: 59, width: 544, height: 27)
        targetField.bezelStyle = .roundedBezel
        targetField.font = .systemFont(ofSize: 13)
        NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)), name: NSControl.textDidChangeNotification, object: targetField)
        card.addSubview(targetField)
        browseButton.target = self
        browseButton.action = #selector(browseClicked)
        browseButton.bezelStyle = .rounded
        browseButton.frame = NSRect(x: 572, y: 57, width: 90, height: 30)
        card.addSubview(browseButton)
        hintLabel.textColor = StudioColor.muted
        hintLabel.font = .systemFont(ofSize: 12)
        hintLabel.frame = NSRect(x: 18, y: 12, width: 644, height: 22)
        card.addSubview(hintLabel)

        func button(_ title: String, _ frame: NSRect, _ action: Selector) -> NSButton {
            let button = NSButton(title: title, target: self, action: action)
            button.bezelStyle = .rounded
            button.frame = frame
            content.addSubview(button)
            return button
        }
        _ = button("Reset strip", NSRect(x: 26, y: 22, width: 100, height: 32), #selector(resetClicked))
        clearButton.target = self
        clearButton.action = #selector(clearClicked)
        clearButton.bezelStyle = .rounded
        clearButton.frame = NSRect(x: 132, y: 22, width: 95, height: 32)
        content.addSubview(clearButton)
        let cancel = button("Cancel", NSRect(x: 490, y: 22, width: 90, height: 32), #selector(cancelClicked))
        cancel.keyEquivalent = "\u{1b}"
        let save = button("Save Changes", NSRect(x: 586, y: 22, width: 124, height: 32), #selector(saveClicked))
        save.bezelColor = StudioColor.accent
        save.keyEquivalent = "\r"
    }

    private func refreshSlots() {
        for i in 0..<5 {
            slotRows[i].configure(with: items[i], selected: i == selected)
        }
        let current = items[selected]
        let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .medium)
        previewIconView.image = NSImage(systemSymbolName: ShortcutSymbols.name(for: current.kind), accessibilityDescription: current.label)?
            .withSymbolConfiguration(config)
        slotHeading.stringValue = String(format: "Edit slot %02d", selected + 1)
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
        targetField.frame.size.width = isWeb ? 644 : 544
        destinationLabel.isHidden = !(isWeb || isPath)
        targetField.isHidden = !(isWeb || isPath)
        browseButton.isHidden = !isPath
        hintLabel.frame = (isWeb || isPath)
            ? NSRect(x: 18, y: 12, width: 644, height: 22)
            : NSRect(x: 18, y: 59, width: 644, height: 40)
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
