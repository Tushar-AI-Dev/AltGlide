import AppKit
import CoreGraphics
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = ShortcutStore.local()
    private let reader = TrackpadReader()
    private var shortcuts: [Shortcut] = []
    private var overlay: OverlayController!
    private var statusItem: NSStatusItem!
    private var statusMenuItem: NSMenuItem!
    private var pauseMenuItem: NSMenuItem!
    private var editor: ShortcutEditorController?
    private var timer: Timer?

    private var stroke: Stroke?
    private var paused = false
    private var detected = false
    private var lastInput: TimeInterval = 0
    private var hideAt: TimeInterval = 0
    private var lastNotice: TimeInterval = 0

    private static var optionDown: Bool {
        CGEventSource.flagsState(.combinedSessionState).contains(.maskAlternate)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        shortcuts = store.load()
        overlay = OverlayController(shortcuts: shortcuts)

        setupMenuBar()
        startReader()
        startTimer()

        if store.needsSetup { openEditor() }
        if let warning = store.warning {
            notify(warning)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openEditor()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        reader.stop()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            if let img = NSImage(systemSymbolName: "a.square.fill", accessibilityDescription: "AltGlide") {
                img.isTemplate = true
                button.image = img
            } else {
                button.title = "A"
            }
            button.toolTip = "AltGlide"
        }

        let menu = NSMenu()
        statusMenuItem = NSMenuItem(title: "Waiting for Option + touch", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        menu.addItem(NSMenuItem(title: "Preview strip", action: #selector(previewStrip), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Dashboard…", action: #selector(openEditor), keyEquivalent: ","))

        pauseMenuItem = NSMenuItem(title: "Pause gestures", action: #selector(togglePause), keyEquivalent: "")
        menu.addItem(pauseMenuItem)

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit AltGlide", action: #selector(quit), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    private func startReader() {
        if !reader.start(onSample: { [weak self] state, x, y in
            self?.handleSample(state: state, x: x, y: y)
        }) {
            statusMenuItem.title = reader.status
            notify(reader.status)
        }
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = Date().timeIntervalSince1970
            if !self.detected && Self.optionDown && self.statusMenuItem.title == "Waiting for Option + touch" {
                self.statusMenuItem.title = "Option detected, waiting for trackpad"
            }
            if self.stroke != nil && (!Self.optionDown || now - self.lastInput > 1.8) {
                self.cancel()
            }
            if self.hideAt != 0 && now >= self.hideAt {
                self.cancel()
            }
        }
    }

    private func handleSample(state: Int, x: Double, y: Double) {
        guard !paused, editor == nil else {
            cancel()
            return
        }

        guard Self.optionDown else {
            if stroke != nil {
                cancel()
            }
            return
        }

        if state < 0 {
            cancel()
            return
        }

        if state == 0 {
            guard let current = stroke else { return }
            let button = current.slot
            let action = current.finish()
            stroke = nil
            if button >= 0 {
                guard shortcuts[button].isAssigned else { cancel(); return }
                overlay.display(button + 5)
                hideAt = Date().timeIntervalSince1970 + 0.52
            } else {
                cancel()
            }
            if !action.isEmpty {
                execute(action: action, steps: 1)
            }
            return
        }

        if !detected {
            detected = true
            statusMenuItem.title = "Trackpad detected"
        }

        lastInput = Date().timeIntervalSince1970
        hideAt = 0

        if stroke == nil {
            stroke = Stroke(x: x, y: y)
        }
        guard let current = stroke else { return }
        let change = current.move(x: x, y: y)
        overlay.display(current.slot)

        if change.steps != 0 {
            execute(action: change.action, steps: change.steps)
        }
    }

    private func execute(action: String, steps: Int) {
        Actions.run(action: action, steps: steps, shortcuts: shortcuts) { [weak self] error in
            if let error {
                self?.notify(error.localizedDescription)
            }
        }
    }

    private func cancel() {
        stroke = nil
        hideAt = 0
        overlay.display(-1)
    }

    private func notify(_ message: String) {
        let now = Date().timeIntervalSince1970
        guard now - lastNotice >= 2.5 else { return }
        lastNotice = now
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            fputs("AltGlide: \(message)\n", stderr)
            return
        }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "AltGlide"
            content.body = message
            let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(req)
        }
    }

    @objc private func previewStrip() {
        cancel()
        overlay.display(shortcuts.firstIndex(where: { $0.isAssigned }) ?? 0)
        hideAt = Date().timeIntervalSince1970 + 2.5
    }

    @objc private func openEditor() {
        if let existing = editor {
            existing.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        cancel()
        let controller = ShortcutEditorController(shortcuts: shortcuts, store: store)
        controller.onSave = { [weak self] updated in
            guard let self else { return }
            self.shortcuts = updated
            self.overlay.setShortcuts(updated)
            self.previewStrip()
        }
        controller.onClose = { [weak self] in
            self?.editor = nil
        }
        editor = controller
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func togglePause() {
        paused.toggle()
        pauseMenuItem.state = paused ? .on : .off
        statusItem.button?.toolTip = paused ? "AltGlide (paused)" : "AltGlide"
        cancel()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
