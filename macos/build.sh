#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app=dist/AltGlide.app
mkdir -p "$app/Contents/MacOS"

echo "Building AltGlide for Apple silicon and Intel..."
for arch in arm64 x86_64; do
    swiftc -O -target "$arch-apple-macosx13.0" \
        -framework AppKit -framework AudioToolbox -framework CoreGraphics \
        -framework QuartzCore -framework UserNotifications \
        Sources/AltGlide/*.swift -o "$work/AltGlide-$arch"
done
binary="$app/Contents/MacOS/AltGlide"
lipo -create "$work/AltGlide-arm64" "$work/AltGlide-x86_64" -output "$binary"
for arch in arm64 x86_64; do
    lipo "$binary" -verify_arch "$arch"
done
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

echo "Testing shortcuts, gestures and trackpad support..."
swiftc -O -target "$(uname -m)-apple-macosx13.0" \
    Sources/AltGlide/{Gestures,Shortcuts,TrackpadReader}.swift Tests/main.swift \
    -o "$work/tests"
"$work/tests"

if [[ ${CI:-} == true ]]; then
    swiftc -framework AppKit -framework QuartzCore \
        Sources/AltGlide/{Shortcuts,Overlay,ShortcutEditor}.swift Tests/Dashboard/main.swift \
        -o "$work/dashboard-tests"
    "$work/dashboard-tests"
fi

mkdir "$work/image"
cp -R "$app" "$work/image/"
cp ../LICENSE README.md "$work/image/"
ln -s /Applications "$work/image/Applications"
hdiutil create -volname AltGlide -srcfolder "$work/image" -ov -format UDZO dist/AltGlide-macOS.dmg
echo "Built $app and dist/AltGlide-macOS.dmg."
