import AppKit
import AudioToolbox
import CoreGraphics
import Foundation

enum ActionError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

final class Actions {
    private static let queue = DispatchQueue(label: "com.altglide.actions", qos: .userInitiated)

    // Media key constants from IOKit/hidsystem/ev_keymap.h
    private static let nxKeyTypeBrightnessUp: UInt32 = 2
    private static let nxKeyTypeBrightnessDown: UInt32 = 3
    private static let nxKeyTypePlay: UInt32 = 16
    private static let nxKeyTypeSoundUp: UInt32 = 0
    private static let nxKeyTypeSoundDown: UInt32 = 1
    private static let nxKeyTypeMute: UInt32 = 7

    static func run(action: String, steps: Int = 1, shortcuts: [Shortcut], completion: @escaping @Sendable (Error?) -> Void) {
        queue.async {
            do {
                try perform(action: action, steps: steps, shortcuts: shortcuts)
                DispatchQueue.main.async { completion(nil) }
            } catch {
                DispatchQueue.main.async { completion(error) }
            }
        }
    }

    private static func perform(action: String, steps: Int, shortcuts: [Shortcut]) throws {
        if action.hasPrefix("Button"),
           let digit = action.last?.wholeNumberValue,
           digit >= 0, digit < shortcuts.count {
            try activate(shortcuts[digit])
            return
        }

        switch action {
        case "V":
            toggleMute()
        case "Circle":
            openApp(paths: ["/System/Applications/Photo Booth.app", "/System/Applications/FaceTime.app"], fallbackName: "Camera")
        case "Caret":
            openApp(paths: ["/Applications/iTerm.app", "/System/Applications/Utilities/Terminal.app"], fallbackName: "Terminal")
        case "Seek":
            try seek(steps: steps)
        case "Volume":
            adjustVolume(steps: steps)
        case "Brightness":
            try adjustBrightness(steps: steps)
        default:
            break
        }
    }

    private static func activate(_ shortcut: Shortcut) throws {
        if let err = shortcut.error(checkExists: true) {
            throw ActionError.message(err)
        }

        switch shortcut.kind {
        case .notes:
            if FileManager.default.fileExists(atPath: "/Applications/Obsidian.app") {
                try openPath("/Applications/Obsidian.app")
            } else {
                openApp(paths: ["/System/Applications/Notes.app"], fallbackName: "Notes")
            }
        case .textEdit:
            openApp(paths: ["/System/Applications/TextEdit.app"], fallbackName: "TextEdit")
        case .chatGPT:
            if FileManager.default.fileExists(atPath: "/Applications/ChatGPT.app") {
                try openPath("/Applications/ChatGPT.app")
            } else if let url = URL(string: "https://chatgpt.com/") {
                openURL(url)
            }
        case .documents:
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
            try openPath(docs.path)
        case .file, .folder:
            try openPath(shortcut.target)
        case .website:
            guard let url = URL(string: shortcut.target) else {
                throw ActionError.message("Invalid website address.")
            }
            openURL(url)
        case .playPause:
            postMediaKey(nxKeyTypePlay)
        case .mute:
            toggleMute()
        }
    }

    private static func openURL(_ url: URL) {
        DispatchQueue.main.async {
            NSWorkspace.shared.open(url)
        }
    }

    private static func openPath(_ path: String) throws {
        let url = URL(fileURLWithPath: path)
        var openError: Error?
        let sem = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            let ok = NSWorkspace.shared.open(url)
            if !ok {
                openError = ActionError.message("Could not open \(url.lastPathComponent).")
            }
            sem.signal()
        }
        sem.wait()
        if let openError {
            throw openError
        }
    }

    private static func openApp(paths: [String], fallbackName: String) {
        for path in paths where FileManager.default.fileExists(atPath: path) {
            DispatchQueue.main.async {
                NSWorkspace.shared.open(URL(fileURLWithPath: path))
            }
            return
        }
        _ = fallbackName
    }

    private static func postMediaKey(_ key: UInt32) {
        func send(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = Int((key << 16) | (down ? 0xa00 : 0xb00))
            guard let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ) else { return }
            event.cgEvent?.post(tap: .cghidEventTap)
        }
        send(down: true)
        send(down: false)
    }

    // MARK: - CoreAudio volume & mute

    private static func defaultOutputDevice() -> AudioObjectID {
        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        return status == noErr ? deviceID : AudioObjectID(kAudioObjectUnknown)
    }

    private static func toggleMute() {
        let device = defaultOutputDevice()
        if device != AudioObjectID(kAudioObjectUnknown) {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var muted: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &muted) == noErr {
                var next: UInt32 = muted == 0 ? 1 : 0
                if AudioObjectSetPropertyData(device, &address, 0, nil, size, &next) == noErr {
                    return
                }
            }
        }
        postMediaKey(nxKeyTypeMute)
    }

    private static func adjustVolume(steps: Int) {
        let device = defaultOutputDevice()
        if device != AudioObjectID(kAudioObjectUnknown) {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var volume: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &volume) == noErr {
                var updated = min(max(volume + Float32(steps) * 0.0625, 0.0), 1.0)
                if AudioObjectSetPropertyData(device, &address, 0, nil, size, &updated) == noErr {
                    return
                }
            }
        }
        let key = steps >= 0 ? nxKeyTypeSoundUp : nxKeyTypeSoundDown
        for _ in 0..<abs(steps) {
            postMediaKey(key)
        }
    }

    // MARK: - Display brightness

    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static func adjustBrightness(steps: Int) throws {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        if let lib = dlopen(path, RTLD_LAZY) {
            defer { dlclose(lib) }
            if let getSym = dlsym(lib, "DisplayServicesGetBrightness"),
               let setSym = dlsym(lib, "DisplayServicesSetBrightness") {
                let getFn = unsafeBitCast(getSym, to: GetBrightnessFn.self)
                let setFn = unsafeBitCast(setSym, to: SetBrightnessFn.self)
                let display = CGMainDisplayID()
                var current: Float = 0
                if getFn(display, &current) == 0 {
                    let target = min(max(current + Float(steps) * 0.05, 0.0), 1.0)
                    if setFn(display, target) == 0 {
                        return
                    }
                }
            }
        }

        // Fallback to native brightness media keys (shows macOS HUD).
        let key = steps >= 0 ? nxKeyTypeBrightnessUp : nxKeyTypeBrightnessDown
        for _ in 0..<abs(steps) {
            postMediaKey(key)
        }
    }

    // MARK: - Media seeking via AppleScript (Music & Spotify)

    private static func seek(steps: Int) throws {
        let delta = steps * 5
        let script = """
        if application "Spotify" is running then
            tell application "Spotify"
                if player state is playing or player state is paused then
                    set pos to (player position) + (\(delta))
                    if pos < 0 then set pos to 0
                    set player position to pos
                    return "ok"
                end if
            end tell
        end if
        if application "Music" is running then
            tell application "Music"
                if player state is playing or player state is paused then
                    set pos to (player position) + (\(delta))
                    if pos < 0 then set pos to 0
                    set player position to pos
                    return "ok"
                end if
            end tell
        end if
        return "none"
        """
        var errorDict: NSDictionary?
        guard let appleScript = NSAppleScript(source: script) else {
            throw ActionError.message("Could not initialize media seek.")
        }
        let result = appleScript.executeAndReturnError(&errorDict)
        if errorDict != nil {
            throw ActionError.message("Allow Automation for AltGlide in System Settings to seek in Music or Spotify.")
        }
        if result.stringValue == "none" {
            throw ActionError.message("No active Music or Spotify session to seek.")
        }
    }
}
