import AppKit

final class ShortcutEditorController: NSWindowController, NSWindowDelegate {
    private struct Choice {
        let kind: ShortcutKind
        let name: String
        let defaultLabel: String
        let hint: String
    }

    private static let choices: [Choice] = [
        Choice(kind: .file, name: "App or file", defaultLabel: "File", hint: "Choose an app (.app), file, or document you trust."),
        Choice(kind: .folder, name: "Folder", defaultLabel: "Folder", hint: "Choose any folder you want to open in Finder."),
        Choice(kind: .website, name: "Website", defaultLabel: "Website", hint: "Opens in your default browser. Use an https:// or http:// address."),
        Choice(kind: .notes, name: "Obsidian or Notes", defaultLabel: "Notes", hint: "Opens Obsidian if installed, otherwise Apple Notes."),
        Choice(kind: .textEdit, name: "TextEdit", defaultLabel: "TextEdit", hint: "Opens Apple TextEdit."),
        Choice(kind: .chatGPT, name: "ChatGPT app or web", defaultLabel: "ChatGPT", hint: "Opens the ChatGPT app if installed, otherwise chatgpt.com."),
        Choice(kind: .documents, name: "Documents folder", defaultLabel: "Documents", hint: "Opens your Documents folder in Finder."),
        Choice(kind: .playPause, name: "Play or pause media", defaultLabel: "Play/Pause", hint: "Sends the macOS play/pause media key."),
        Choice(kind: .mute, name: "Toggle mute", defaultLabel: "Mute", hint: "Mutes or unmutes your system audio output.")
    ]

    private let store: ShortcutStore
    private let original: [Shortcut]
    private var items: [Shortcut]
    private var selected = 0
    private var loading = false

    private var slotButtons: [NSButton] = []
    private let nameField = NSTextField()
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
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "AltGlide — Customize shortcuts"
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

        let title = NSTextField(labelWithString: "Customize shortcuts")
        title.font = NSFont.systemFont(ofSize: 18, weight: .bold)
        title.frame = NSRect(x: 24, y: 348, width: 590, height: 28)
        content.addSubview(title)

        let subtitle = NSTextField(labelWithString: "Choose a button in left-to-right order, then set what it opens.")
        subtitle.textColor = .secondaryLabelColor
        subtitle.frame = NSRect(x: 24, y: 325, width: 590, height: 20)
        content.addSubview(subtitle)

        let topDivider = NSBox(frame: NSRect(x: 24, y: 312, width: 592, height: 1))
        topDivider.boxType = .separator
        content.addSubview(topDivider)

        for i in 0..<5 {
            let btn = NSButton(title: "", target: self, action: #selector(slotClicked(_:)))
            btn.tag = i
            btn.bezelStyle = .rounded
            btn.alignment = .left
            btn.frame = NSRect(x: 24, y: 256 - i * 44, width: 196, height: 36)
            content.addSubview(btn)
            slotButtons.append(btn)
        }

        let nameLabel = NSTextField(labelWithString: "Button name")
        nameLabel.frame = NSRect(x: 244, y: 274, width: 372, height: 18)
        content.addSubview(nameLabel)

        nameField.frame = NSRect(x: 244, y: 246, width: 372, height: 24)
        nameField.target = self
        nameField.action = #selector(fieldEdited)
        NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)), name: NSControl.textDidChangeNotification, object: nameField)
        content.addSubview(nameField)

        let actionLabel = NSTextField(labelWithString: "Action")
        actionLabel.frame = NSRect(x: 244, y: 214, width: 372, height: 18)
        content.addSubview(actionLabel)

        for choice in Self.choices {
            actionPopup.addItem(withTitle: choice.name)
        }
        actionPopup.frame = NSRect(x: 242, y: 182, width: 376, height: 26)
        actionPopup.target = self
        actionPopup.action = #selector(actionChanged)
        content.addSubview(actionPopup)

        destinationLabel.frame = NSRect(x: 244, y: 152, width: 372, height: 18)
        content.addSubview(destinationLabel)

        targetField.frame = NSRect(x: 244, y: 124, width: 280, height: 24)
        NotificationCenter.default.addObserver(self, selector: #selector(textDidChange(_:)), name: NSControl.textDidChangeNotification, object: targetField)
        content.addSubview(targetField)

        browseButton.target = self
        browseButton.action = #selector(browseClicked)
        browseButton.bezelStyle = .rounded
        browseButton.frame = NSRect(x: 530, y: 120, width: 88, height: 32)
        content.addSubview(browseButton)

        hintLabel.textColor = .secondaryLabelColor
        hintLabel.font = NSFont.systemFont(ofSize: 12)
        hintLabel.frame = NSRect(x: 244, y: 74, width: 372, height: 40)
        content.addSubview(hintLabel)

        let bottomDivider = NSBox(frame: NSRect(x: 24, y: 62, width: 592, height: 1))
        bottomDivider.boxType = .separator
        content.addSubview(bottomDivider)

        let resetBtn = NSButton(title: "Reset this button", target: self, action: #selector(resetClicked))
        resetBtn.bezelStyle = .rounded
        resetBtn.frame = NSRect(x: 24, y: 18, width: 152, height: 32)
        content.addSubview(resetBtn)

        let cancelBtn = NSButton(title: "Cancel", target: self, action: #selector(cancelClicked))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: 416, y: 18, width: 88, height: 32)
        content.addSubview(cancelBtn)

        let saveBtn = NSButton(title: "Save changes", target: self, action: #selector(saveClicked))
        saveBtn.bezelStyle = .rounded
        saveBtn.keyEquivalent = "\r"
        saveBtn.frame = NSRect(x: 508, y: 18, width: 112, height: 32)
        content.addSubview(saveBtn)
    }

    private func refreshSlots() {
        for i in 0..<5 {
            slotButtons[i].title = "\(i + 1)   \(items[i].label)"
            slotButtons[i].state = i == selected ? .on : .off
        }
    }

    private func selectSlot(_ slot: Int) {
        loading = true
        selected = slot
        let item = items[slot]
        nameField.stringValue = item.label
        if let idx = Self.choices.firstIndex(where: { $0.kind == item.kind }) {
            actionPopup.selectItem(at: idx)
            hintLabel.stringValue = Self.choices[idx].hint
        }
        targetField.stringValue = item.target

        let isWeb = item.kind == .website
        let isPath = item.kind == .file || item.kind == .folder
        destinationLabel.stringValue = isWeb ? "Website address" : "Destination"
        targetField.placeholderString = isWeb ? "https://example.com" : "Browse or enter a full path"
        targetField.frame.size.width = isWeb ? 372 : 280
        destinationLabel.isHidden = !(isWeb || isPath)
        targetField.isHidden = !(isWeb || isPath)
        browseButton.isHidden = !isPath
        hintLabel.frame.origin.y = (isWeb || isPath) ? 74 : 114
        refreshSlots()
        loading = false
    }

    @objc private func slotClicked(_ sender: NSButton) {
        selectSlot(sender.tag)
    }

    @objc private func fieldEdited() {
        applyEdits()
    }

    @objc private func textDidChange(_ notification: Notification) {
        applyEdits()
    }

    private func applyEdits() {
        guard !loading else { return }
        let rawLabel = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let clipped = String(rawLabel.prefix(Shortcut.maxLabel))
        items[selected].label = clipped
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
            panel.message = "Choose an app, file, or document"
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.treatsFilePackagesAsDirectories = false
        }
        panel.allowsMultipleSelection = false

        guard let window else { return }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, let url = panel.url else { return }
            self.targetField.stringValue = url.path
            if self.nameField.stringValue == "File" || self.nameField.stringValue == "Folder" {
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
        items[selected] = Shortcut.defaults()[selected]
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
