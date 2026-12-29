import AppKit

// Exercise the real AppKit controls using a temporary settings directory.
let app = NSApplication.shared
let root = FileManager.default.temporaryDirectory.appendingPathComponent("AltGlideDashboard-\(UUID())")
defer { try? FileManager.default.removeItem(at: root) }
let store = ShortcutStore(directoryURL: root)

func views(_ parent: NSView) -> [NSView] {
    [parent] + parent.subviews.flatMap { views($0) }
}
func controls(_ editor: ShortcutEditorController) -> [NSControl] {
    views(editor.window!.contentView!).compactMap { $0 as? NSControl }
}
func click(_ editor: ShortcutEditorController, _ title: String) {
    let button = controls(editor).compactMap { $0 as? NSButton }.first { $0.title == title }!
    precondition(button.isEnabled && button.sendAction(button.action, to: button.target))
}
func choices(_ editor: ShortcutEditorController) -> NSPopUpButton {
    controls(editor).compactMap { $0 as? NSPopUpButton }.first!
}

let editor = ShortcutEditorController(shortcuts: store.load(), store: store)
let picker = choices(editor)
precondition(picker.itemTitles == ["Folder", "App", "Web", "Mute", "Play/Pause"])
precondition(picker.indexOfSelectedItem == -1)
picker.selectItem(withTitle: "Mute")
precondition(picker.sendAction(picker.action, to: picker.target))
click(editor, "Save Changes")
let saved = store.load()
precondition(saved[0].kind == .mute && !saved[1].isAssigned)

let reopened = ShortcutEditorController(shortcuts: saved, store: store)
precondition(choices(reopened).titleOfSelectedItem == "Mute")
click(reopened, "Reset strip")
precondition(choices(reopened).indexOfSelectedItem == -1)
click(reopened, "Cancel")
precondition(store.load() == saved)

let clearing = ShortcutEditorController(shortcuts: store.load(), store: store)
click(clearing, "Clear slot")
click(clearing, "Save Changes")
precondition(store.load() == Shortcut.defaults())
print("Dashboard passed: five actions, empty slots, save, reopen, reset, cancel and clear.")
