import Foundation

var count = 0
func check(_ ok: Bool, _ label: String) {
    if !ok {
        fputs("FAIL: \(label)\n", stderr)
        exit(1)
    }
    count += 1
}

// 1. All five top-strip buttons
for i in 0..<5 {
    check(Stroke(x: 0.1 + Double(i) * 0.2, y: 0.1).finish() == "Button\(i)", "button \(i)")
}

// 2. Slide highlight, jitter hysteresis, selection, cancel
let slide = Stroke(x: 0.1, y: 0.05)
_ = slide.move(x: 0.5, y: 0.08)
check(slide.slot == 2, "highlight")
_ = slide.move(x: 0.601, y: 0.1)
check(slide.slot == 2, "jitter")
_ = slide.move(x: 0.9, y: 0.1)
check(slide.finish() == "Button4", "selection")
_ = slide.move(x: 0.9, y: 0.4)
check(slide.finish() == "", "cancel")

// 3. Edge sliders: brightness, volume, seek
let left = Stroke(x: 0.05, y: 0.06)
let leftMove = left.move(x: 0.05, y: 0.12)
check(leftMove.action == "Brightness" && leftMove.steps == -1 && left.finish() == "", "corner brightness")

let volMove = Stroke(x: 0.95, y: 0.6).move(x: 0.94, y: 0.5)
check(volMove.action == "Volume" && volMove.steps == 2, "volume")

let rewindMove = Stroke(x: 0.5, y: 0.95).move(x: 0.34, y: 0.95)
check(rewindMove.action == "Seek" && rewindMove.steps == -2, "rewind")

let forwardMove = Stroke(x: 0.5, y: 0.95).move(x: 0.57, y: 0.95)
check(forwardMove.action == "Seek" && forwardMove.steps == 1, "forward")

// 4. Center shapes: Circle (CW/CCW), V, Caret
for sign in [-1.0, 1.0] {
    let circle = Stroke(x: 0.7, y: 0.5)
    for i in 1...48 {
        let a = sign * Double(i) * .pi / 24.0
        _ = circle.move(x: 0.5 + 0.2 * cos(a), y: 0.5 + 0.25 * sin(a))
    }
    check(circle.finish() == "Circle", "circle sign \(sign)")

    let shape = Stroke(x: 0.3, y: 0.5 - 0.15 * sign)
    _ = shape.move(x: 0.5, y: 0.5 + 0.15 * sign)
    _ = shape.move(x: 0.7, y: 0.5 - 0.15 * sign)
    check(shape.finish() == (sign == 1.0 ? "V" : "Caret"), "shape sign \(sign)")
}

// 5. Trackpad coordinate validation
check(TrackpadReader.isValidNormalized(x: 0.5, y: 0.5), "valid coord")
check(!TrackpadReader.isValidNormalized(x: .nan, y: 0.5), "nan coord")
check(!TrackpadReader.isValidNormalized(x: .infinity, y: 0.5), "inf coord")
check(!TrackpadReader.isValidNormalized(x: 2.0, y: 0.5), "out of range coord")
check(TrackpadReader.frameworkAvailable(), "MultitouchSupport framework available")

// 6. Shortcut store, validation, and corrupt-config recovery
let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("AltGlideTest-\(UUID().uuidString)")
try! FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tempDir) }

let store = ShortcutStore(directoryURL: tempDir)
let defaults = store.load()
check(store.needsSetup, "first launch opens dashboard")
check(defaults.count == 5 && defaults.prefix(3).allSatisfy { $0 == .empty && !$0.isAssigned }, "three empty slots")
check(defaults[3].kind == .playPause && defaults[4].kind == .mute, "media controls only")
check(Shortcut(label: "Invisible", kind: .empty).error(checkExists: false) != nil, "no hidden assignment")
check(ShortcutKind.allCases.count == 6, "five actions plus empty")

let sampleFile = tempDir.appendingPathComponent("sample.txt")
try! "hello".write(to: sampleFile, atomically: true, encoding: .utf8)

let fakeApp = tempDir.appendingPathComponent("Demo.app")
try! FileManager.default.createDirectory(at: fakeApp, withIntermediateDirectories: true)

var items = defaults
items[0] = Shortcut(label: "Folder", kind: .folder, target: tempDir.path)
items[1] = Shortcut(label: "My AI", kind: .web, target: "https://example.org/chat?q=hello%20world")
items[2] = Shortcut(label: "Demo App", kind: .app, target: fakeApp.path)
items[3] = Shortcut(label: "Music", kind: .playPause)
items[4] = .empty
check(items.allSatisfy { $0.error(checkExists: true) == nil }, "valid targets including .app bundle")

try! store.save(items)
check(ShortcutStore(directoryURL: tempDir).load() == items, "restore edited shortcuts")

check(Shortcut(label: " ", kind: .mute).error(checkExists: false) != nil, "empty name")
check(Shortcut(label: String(repeating: "x", count: Shortcut.maxLabel + 1), kind: .mute).error(checkExists: false) != nil, "long name")
check(Shortcut(label: "Bad\nName", kind: .mute).error(checkExists: false) != nil, "control char in label")

for bad in ["example.org", "file:///Applications/Notes.app", "javascript:alert(1)", "https://", "https://a:b@example.org/"] {
    check(Shortcut(label: "Web", kind: .web, target: bad).error(checkExists: false) != nil, "invalid website \(bad)")
}

check(Shortcut(label: "Rel", kind: .app, target: "readme.txt").error(checkExists: false) != nil, "relative file")
check(Shortcut(label: "DirAsFile", kind: .app, target: tempDir.path).error(checkExists: true) != nil, "folder as file")
check(Shortcut(label: "FileAsDir", kind: .folder, target: sampleFile.path).error(checkExists: true) != nil, "file as folder")
check(Shortcut(label: "Missing", kind: .folder, target: tempDir.appendingPathComponent("missing").path).error(checkExists: true) != nil, "missing folder")

let jsonURL = tempDir.appendingPathComponent("shortcuts.json")
let legacy = #"[{"label":"Notes","kind":"Notes"},{"label":"ChatGPT","kind":"ChatGPT"},{"label":"Documents","kind":"Documents"},{"label":"Play/Pause","kind":"PlayPause"},{"label":"Mute","kind":"Mute"}]"#
try! legacy.write(to: jsonURL, atomically: true, encoding: .utf8)
check(store.load() == defaults && store.warning == nil, "retire old presets")
check(try! String(contentsOf: jsonURL, encoding: .utf8) == legacy, "wait for explicit save")
try! store.save(items)
let oldKinds = try! String(contentsOf: jsonURL, encoding: .utf8).replacingOccurrences(of: "\"App\"", with: "\"File\"").replacingOccurrences(of: "\"Web\"", with: "\"Website\"")
try! oldKinds.write(to: jsonURL, atomically: true, encoding: .utf8)
check(store.load() == items && !store.needsSetup, "preserve supported user assignments")
for broken in ["{", "null", "[]", "[null,null,null,null,null]", "[{\"label\":\"x\",\"kind\":\"Unknown\"}]"] {
    try! broken.write(to: jsonURL, atomically: true, encoding: .utf8)
    let recovered = store.load()
    check(recovered == defaults && store.warning != nil, "bad config recovery: \(broken)")
    let preserved = try! String(contentsOf: jsonURL, encoding: .utf8)
    check(preserved == broken, "preserve unreadable config: \(broken)")
}

try! store.save(defaults)
check(store.load() == defaults && store.warning == nil, "save after recovery")

print("\(count) checks passed")
