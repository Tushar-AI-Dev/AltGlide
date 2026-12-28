# AltGlide for macOS

Hold either **Option (⌥)** key and slide one finger across your trackpad to launch apps and control media.

## Build and run

Requires macOS 13 (Ventura) or later and the Apple Command Line Tools (`swiftc`). No Xcode project or third-party dependencies are required.

```sh
cd macos
./build.sh
open dist/AltGlide.app
```

Look for the **A** icon in the macOS menu bar. Click it to preview the strip, customize shortcuts, pause gestures, check trackpad detection, or quit.

To start at login, add `AltGlide.app` (after moving it to `/Applications`) under **System Settings → General → Login Items**.

## Customize shortcuts

Click the menu bar icon and select **Customize shortcuts…**. Choose any of the five buttons in left-to-right order, pick an action, and enter a short label (up to 18 characters). Changes apply immediately when you click **Save changes**.

| To open | Choose | Then |
| --- | --- | --- |
| An app (`.app`) or file | App or file | Browse to an application, file, or document. |
| A folder | Folder | Browse to a folder to open in Finder. |
| A website | Website | Paste a full `https://` or `http://` address. |
| A built-in action | Obsidian/Notes, TextEdit, ChatGPT, Documents, Play/Pause, or Mute | Edit the label if desired. |

Preferences are stored in `~/Library/Application Support/AltGlide/shortcuts.json`. Unreadable config files are preserved untouched while AltGlide safely falls back to defaults until you save again.

## Controls

Hold either **Option (⌥)** key before touching the trackpad with one finger. Slide along the top 16% to highlight a button. Lift your finger while holding Option to run it. Release Option first to cancel.

| Default button | Action |
| --- | --- |
| Notes | Open Obsidian if installed, otherwise Apple Notes |
| ChatGPT | Open the ChatGPT app if installed, otherwise `chatgpt.com` |
| Documents | Open `~/Documents` in Finder |
| Play/Pause | Send the macOS play/pause media key |
| Mute | Toggle system output mute |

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
- The local build is ad-hoc signed. If you copy `AltGlide.app` from another machine, clear quarantine or rebuild locally with `./build.sh`.

## Tests

`./build.sh` compiles the app bundle and runs the Swift test suite covering gesture recognition (all 5 buttons, slide/hysteresis/cancel, brightness/volume/seek edge sliders, circle/V/caret shapes), normalized coordinate validation, framework availability, shortcut validation (including `.app` bundles), and corrupt-config recovery.
