import AppKit

// Ensure single instance per user.
let bundleID = Bundle.main.bundleIdentifier ?? "com.altglide.macos"
let currentPID = ProcessInfo.processInfo.processIdentifier
let duplicates = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    .filter { $0.processIdentifier != currentPID }
if !duplicates.isEmpty {
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
