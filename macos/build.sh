#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

mkdir -p dist/AltGlide.app/Contents/MacOS

echo "Compiling AltGlide for macOS..."
swiftc -O \
    -target "$(uname -m)-apple-macosx13.0" \
    -framework AppKit \
    -framework AudioToolbox \
    -framework CoreGraphics \
    -framework UserNotifications \
    Sources/AltGlide/Gestures.swift \
    Sources/AltGlide/Shortcuts.swift \
    Sources/AltGlide/TrackpadReader.swift \
    Sources/AltGlide/Actions.swift \
    Sources/AltGlide/Overlay.swift \
    Sources/AltGlide/ShortcutEditor.swift \
    Sources/AltGlide/AppDelegate.swift \
    Sources/AltGlide/main.swift \
    -o dist/AltGlide.app/Contents/MacOS/AltGlide

cp Info.plist dist/AltGlide.app/Contents/Info.plist

if command -v codesign >/dev/null 2>&1; then
    codesign --force --sign - --deep dist/AltGlide.app
fi

echo "Building and running test suite..."
swiftc -O \
    -target "$(uname -m)-apple-macosx13.0" \
    Sources/AltGlide/Gestures.swift \
    Sources/AltGlide/Shortcuts.swift \
    Sources/AltGlide/TrackpadReader.swift \
    Tests/main.swift \
    -o /tmp/altglide-macos-tests

/tmp/altglide-macos-tests
rm -f /tmp/altglide-macos-tests

echo "Built dist/AltGlide.app successfully."
