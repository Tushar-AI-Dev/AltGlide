import AppKit
import UniformTypeIdentifiers

private enum StudioColor {
    static let ink = NSColor(white: 0.12, alpha: 1)
    static let muted = NSColor(white: 0.39, alpha: 1)
}

private final class StudioButton: NSButton {
    enum Style { case primary, outline, quiet }
    var style = Style.outline

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: rect.height/2, yRadius: rect.height/2)
        if style == .primary {
            StudioColor.ink.setFill()
            path.fill()
        } else if style == .outline {
            NSColor.white.withAlphaComponent(0.68).setFill()
            path.fill()
            NSColor.white.withAlphaComponent(0.95).setStroke()
            path.stroke()
        }
        if isHighlighted {
            (style == .primary ? NSColor.white : .black).withAlphaComponent(0.09).setFill()
            path.fill()
        }
        let color = style == .primary ? NSColor.white : style == .quiet ? StudioColor.muted : StudioColor.ink
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: style == .primary ? .semibold : .medium),
            .foregroundColor: color
        ]
        let size = title.size(withAttributes: attributes)
        title.draw(at: NSPoint(x: (bounds.width-size.width)/2, y: (bounds.height-size.height)/2), withAttributes: attributes)
    }
}

private final class SlotRowButton: NSButton {
    private var kind = ShortcutKind.empty
    private var selectedSlot = false
    private var hovered = false

    init(tag: Int, target: AnyObject, action: Selector) {
        super.init(frame: .zero)
        self.tag = tag
        self.target = target
        self.action = action
        isBordered = false
        focusRingType = .exterior
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError() }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }

    func configure(with shortcut: Shortcut, selected: Bool) {
        kind = shortcut.kind
        selectedSlot = selected
        title = shortcut.isAssigned ? shortcut.label : "Empty"
        setAccessibilityLabel("Slot \(tag + 1), \(title)")
        setAccessibilitySelected(selected)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 18, yRadius: 18)
        if selectedSlot || hovered || isHighlighted {
            let tint = selectedSlot ? StudioColor.ink : NSColor.white
            NSGradient(starting: tint.withAlphaComponent(selectedSlot ? 0.82 : 0.56),
                       ending: tint.withAlphaComponent(selectedSlot ? 0.97 : 0.32))?.draw(in: shape, angle: 90)
            NSColor.white.withAlphaComponent(0.65).setStroke()
            shape.stroke()
        }
        let color = selectedSlot ? NSColor.white : kind == .empty ? StudioColor.muted : StudioColor.ink
        let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .medium)
            .applying(.init(hierarchicalColor: color))
        if let symbol = NSImage(systemSymbolName: ShortcutSymbols.name(for: kind), accessibilityDescription: nil)?.withSymbolConfiguration(config) {
            symbol.draw(in: NSRect(x: bounds.midX-symbol.size.width/2, y: 24-symbol.size.height/2,
                                   width: symbol.size.width, height: symbol.size.height))
        }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        title.draw(in: NSRect(x: 6, y: 43, width: bounds.width-12, height: 21),
                   withAttributes: [.paragraphStyle: style, .foregroundColor: color,
                                    .font: NSFont.systemFont(ofSize: 12.5, weight: .medium)])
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
    private let slotHeading = NSTextField(labelWithString: "")
    private let nameField = NSTextField()
    private let clearButton = StudioButton(title: "Clear slot", target: nil, action: nil)
    private let actionPopup = NSPopUpButton()
    private let destinationLabel = NSTextField(labelWithString: "Destination")
    private let targetField = NSTextField()
    private let browseButton = StudioButton(title: "Browse…", target: nil, action: nil)
    private let hintLabel = NSTextField(wrappingLabelWithString: "")

    var onSave: (([Shortcut]) -> Void)?
    var onClose: (() -> Void)?

    init(shortcuts: [Shortcut], store: ShortcutStore) {
        self.store = store
        self.original = shortcuts
        self.items = shortcuts

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 476),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "AltGlide Dashboard"
        window.appearance = NSAppearance(named: .aqua)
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

    private let fields = NSView()
    private let picker = NSView()

    private func buildUI() {
        guard let window, let content = window.contentView else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        let frost = NSVisualEffectView(frame: content.bounds)
        frost.material = .sidebar
        frost.state = .active
        frost.blendingMode = .behindWindow
        frost.autoresizingMask = [.width, .height]
        content.addSubview(frost)
        let film = NSView(frame: content.bounds)
        film.autoresizingMask = [.width, .height]
        film.wantsLayer = true
        film.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.32).cgColor
        content.addSubview(film)
        func label(_ parent: NSView, _ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat,
                   _ weight: NSFont.Weight, _ color: NSColor = StudioColor.muted) {
            let field = NSTextField(labelWithString: text)
            field.font = .systemFont(ofSize: size, weight: weight)
            field.textColor = color
            field.sizeToFit()
            field.frame.origin = NSPoint(x: x, y: y)
            parent.addSubview(field)
        }
        func button(_ parent: NSView, _ title: String, _ frame: NSRect,
                    _ action: Selector, _ style: StudioButton.Style) -> StudioButton {
            let b = StudioButton(title: title, target: self, action: action)
            b.isBordered = false
            b.frame = frame
            b.style = style
            parent.addSubview(b)
            return b
        }

        label(content, "AltGlide", 30, 407, 25, .bold, StudioColor.ink)
        label(content, "Hold Option and slide along the top edge of your trackpad.", 30, 382, 13, .regular)
        _ = button(content, "Reset strip", NSRect(x: 562, y: 400, width: 96, height: 32), #selector(resetClicked), .quiet)

        let stripFrame = NSRect(x: 30, y: 276, width: 620, height: 84)
        let strip = NSView(frame: stripFrame)
        // Keep the controls above the material so they also appear in window captures.
        strip.wantsLayer = true
        strip.layer?.cornerRadius = 24
        strip.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.52).cgColor
        strip.layer?.borderColor = NSColor.white.withAlphaComponent(0.85).cgColor
        strip.layer?.borderWidth = 1
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: stripFrame)
            glass.style = .regular
            glass.cornerRadius = 24
            glass.contentView = NSView(frame: strip.bounds)
            content.addSubview(glass)
            strip.layer?.backgroundColor = nil
            strip.layer?.borderWidth = 0
        }
        #endif
        content.addSubview(strip)
        for i in 0..<5 {
            let slot = SlotRowButton(tag: i, target: self, action: #selector(slotClicked(_:)))
            slot.frame = NSRect(x: 6+i*122, y: 6, width: 120, height: 72)
            strip.addSubview(slot)
            slotRows.append(slot)
        }

        slotHeading.frame = NSRect(x: 30, y: 222, width: 452, height: 25)
        slotHeading.font = .systemFont(ofSize: 17, weight: .semibold)
        slotHeading.textColor = StudioColor.ink
        content.addSubview(slotHeading)
        clearButton.target = self
        clearButton.action = #selector(clearClicked)
        clearButton.isBordered = false
        clearButton.style = .quiet
        clearButton.frame = NSRect(x: 570, y: 220, width: 88, height: 32)
        content.addSubview(clearButton)

        fields.frame = NSRect(x: 30, y: 72, width: 620, height: 142)
        picker.frame = fields.frame
        content.addSubview(fields)
        content.addSubview(picker)
        label(picker, "Choose what happens when you lift your finger.", 0, 116, 13, .regular)
        for (i, choice) in Self.choices.enumerated() {
            actionPopup.addItem(withTitle: choice.name)
            let tile = button(picker, choice.name, NSRect(x: i*126, y: 50, width: 116, height: 42), #selector(assign(_:)), .outline)
            tile.tag = i
            tile.toolTip = choice.hint
        }

        label(fields, "Action", 0, 117, 12, .medium)
        label(fields, "Button name", 320, 117, 12, .medium)
        actionPopup.frame = NSRect(x: 0, y: 81, width: 300, height: 30)
        actionPopup.controlSize = .large
        actionPopup.target = self
        actionPopup.action = #selector(actionChanged)
        fields.addSubview(actionPopup)
        nameField.frame = NSRect(x: 320, y: 82, width: 300, height: 30)
        nameField.placeholderString = "Short button name"
        destinationLabel.frame = NSRect(x: 0, y: 50, width: 610, height: 17)
        destinationLabel.font = .systemFont(ofSize: 12, weight: .medium)
        destinationLabel.textColor = StudioColor.muted
        fields.addSubview(destinationLabel)
        targetField.frame = NSRect(x: 0, y: 14, width: 520, height: 30)
        for field in [nameField, targetField] {
            field.bezelStyle = .roundedBezel
            field.controlSize = .large
            field.font = .systemFont(ofSize: 13)
            fields.addSubview(field)
            NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)),
                name: NSControl.textDidChangeNotification, object: field)
        }
        browseButton.target = self
        browseButton.action = #selector(browseClicked)
        browseButton.isBordered = false
        browseButton.frame = NSRect(x: 530, y: 12, width: 90, height: 34)
        fields.addSubview(browseButton)
        hintLabel.textColor = StudioColor.muted
        hintLabel.font = .systemFont(ofSize: 13)
        hintLabel.frame = NSRect(x: 0, y: 18, width: 620, height: 36)
        fields.addSubview(hintLabel)

        let divider = NSBox(frame: NSRect(x: 30, y: 67, width: 620, height: 1))
        divider.boxType = .separator
        content.addSubview(divider)
        button(content, "Cancel", NSRect(x: 434, y: 16, width: 82, height: 36), #selector(cancelClicked), .quiet).keyEquivalent = "\u{1b}"
        let save = button(content, "Save Changes", NSRect(x: 526, y: 16, width: 124, height: 36), #selector(saveClicked), .primary)
        save.keyEquivalent = "\r"
    }

    @objc private func assign(_ sender: NSButton) {
        actionPopup.selectItem(at: sender.tag)
        actionChanged()
        window?.makeFirstResponder(targetField.isHidden ? nameField : targetField)
    }

    private func refreshSlots() {
        for i in items.indices {
            slotRows[i].configure(with: items[i], selected: i == selected)
        }
        let assigned = items[selected].isAssigned
        slotHeading.stringValue = assigned ? "Edit slot \(selected+1)" : "Add a shortcut to slot \(selected+1)"
        clearButton.isHidden = !assigned
        fields.isHidden = !assigned
        picker.isHidden = assigned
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
        targetField.frame.size.width = isWeb ? 620 : 520
        destinationLabel.isHidden = !(isWeb || isPath)
        targetField.isHidden = !(isWeb || isPath)
        browseButton.isHidden = !isPath
        hintLabel.isHidden = isWeb || isPath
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
