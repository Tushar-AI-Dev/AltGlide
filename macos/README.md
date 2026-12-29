# AltGlide for macOS

Hold either **Option (⌥)** key and slide one finger across your trackpad to launch apps and control media.

## Download and set up

1. Download [AltGlide-macOS.dmg](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-macOS.dmg) for macOS 13 or later on Apple silicon or Intel.
2. Quit any older copy. Open the disk image, drag **AltGlide** to **Applications**, then launch it from there.
3. The dashboard opens on first use. Reopen **AltGlide.app** or use **A → Dashboard** in the menu bar at any time.

The build is ad-hoc signed and has not been notarized by Apple. If macOS blocks the download, you can build from the source below. No developer tools are needed to use the packaged app.

## Customize your strip

The first three slots start empty. Slot 4 is **Play/Pause** and slot 5 is **Mute**. An empty slot never launches anything.

Choose a slot, select one of the five actions and edit the label (up to 18 characters).

| Action | Destination |
| --- | --- |
| Folder | Choose a folder to open in Finder. |
| App | Browse to an application bundle ending in `.app`. |
| Web | Enter a full `https://` or `http://` address. |
| Mute | Toggle system audio. |
| Play/Pause | Play or pause media. |

**Clear slot** removes one assignment. **Reset strip** restores the three blanks and two media controls. **Save Changes** applies the layout and previews the strip. **Cancel** leaves your previous settings in place.

Settings are stored in `~/Library/Application Support/AltGlide/shortcuts.json`. On upgrade, supported app, web, folder and media assignments carry over. Retired presets and direct document actions become empty. The original file stays untouched until you save.

To start at login, add AltGlide under **System Settings → General → Login Items**.

## Controls

Hold either **Option (⌥)** key before touching the trackpad. Slide along the top 16% with one finger. Lift while holding Option to run the highlighted shortcut, or release Option first to cancel.

| While holding Option | Action |
| --- | --- |
| Left edge, slide vertically | Adjust built-in display brightness |
| Right edge, slide vertically | Adjust system output volume |
| Bottom edge, slide horizontally | Seek five seconds per step in Music or Spotify |
| Draw a circle in the center | Open Photo Booth (or FaceTime) |
| Draw V in the center | Toggle mute |
| Draw ∧ in the center | Open iTerm (if installed) or Terminal |

## Permissions and notes

- Trackpad coordinates are read via macOS `MultitouchSupport.framework` loaded dynamically at runtime; the cursor remains responsive during gestures.
- Option key detection uses `CGEventSource.flagsState(.combinedSessionState)` without blocking or altering normal Option shortcuts.
- Seeking in Music or Spotify prompts once for macOS Automation permission.

## Build from source

Install the Apple Command Line Tools, then run these commands from the repository root.

```sh
cd macos
./build.sh
open dist/AltGlide.app
```

The script builds a universal executable, checks both architectures, runs gesture and configuration tests and creates the disk image in `dist`. The GitHub workflow also exercises the AppKit dashboard and verifies the DMG.
