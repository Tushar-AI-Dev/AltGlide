# AltGlide for KDE

Hold **Left Alt** or **Right Alt**, touch the top edge of the built-in touchpad, and slide horizontally. The highlighted button follows your finger. Lift your finger while holding Alt to run the action. To cancel, release both Alt keys before lifting. The overlay floats above the bottom panel without taking keyboard focus or intercepting clicks.

![The five buttons with Book selected](strip-preview.png)

| Button | Action |
| --- | --- |
| Notes | Open the Obsidian desktop launcher, or Kate if the launcher is absent |
| ChatGPT | Open the installed ChatGPT desktop app |
| Book | Open the PDF folder `/mnt/shared/AIML/AIML/pdf` in the file manager |
| Play/Pause | Toggle playback in a media player that supports MPRIS |
| Mute | Toggle KDE’s output mute |

A short confirmation appears after a button is selected.

![Book confirmation](chip-preview.png)

## Other gestures

| Start location | Gesture |
| --- | --- |
| Left edge | Slide up or down for brightness |
| Right edge | Slide up or down for volume |
| Bottom edge | Slide left or right to seek by five seconds per step |
| Center | Draw a circle to open Camera, V for mute, or ∧ for Konsole, then lift |

Use the upper 16% of the pad for buttons and the outer 18% on either side for vertical sliders. A vertical swipe starting in a corner controls the corresponding side. Volume uses KDE’s native increments and limits. Alt retains its normal keyboard function, including AltGr where configured. The reader shares the touchpad with KDE so that finger lifts and button releases always reach the desktop. The pointer can move and taps or Alt-drag can still affect the active window.

## Camera

Hold either Alt key, draw a circle in the center, and lift your finger. The camera preview opens without taking a photo. Click the shutter to save a photo in the default Pictures folder. Minimize to stop the preview, or press Esc to close the camera. Drawing another circle brings the same window back. Play/Pause is still on the top strip.

## Settings

Edit [the example](actions.json) only for a fresh installation. Your active settings are in `~/.config/zincwolf/actions.json`. The client reads them on every Alt hold. The optional `buttons` array has five entries, in left-to-right order. For example, these settings replace Notes with a file manager shortcut.

```json
{
  "buttons": [["dolphin"], "ChatGPT", "Book", "PlayPause", "Mute"],
  "bookDirectory": "/mnt/shared/AIML/AIML/pdf",
  "circle": "Camera",
  "v": "Mute",
  "caret": ["konsole"]
}
```

Set `bookDirectory` to change the folder Book opens. Use Notes, ChatGPT, Book, Camera, PlayPause, Mute, Previous, Next, or a command and its arguments in an array. Only configure trusted commands. If you see four buttons when pressing Alt alone, the old reader is still running. It uses the original tap0 through tap3 settings until you update the reader.

## Install and maintain

AltGlide keeps the original `zincwolf` service IDs, socket and settings paths so existing installations keep their bindings.

Run `./install.sh` as your desktop user in this directory. The installer uses sudo for the system socket and restricted sensor service. The KDE client starts at graphical login. The device paths match this laptop’s ELAN touchpad and AT keyboard. The overlay uses PyQt6, Qt Quick, Qt Multimedia, Qt SVG and the KDE LayerShell QML module on Wayland. Run `/usr/bin/python3 -I overlay.py --preview` to preview the UI without triggering any action.

The restricted reader uses a kernel filter for the Alt keys and processes touch reports while active. If the kernel cannot filter key events, it polls Alt state every 5 ms. It sends gesture names, button indices, and session checks over a local socket. The KDE client handles actions and display separately from session checks.

Pause with `systemctl --user stop zincwolf-client` and resume with `systemctl --user start zincwolf-client`. For diagnostics use `journalctl --user -u zincwolf-client -n 30` and `sudo journalctl -u 'zincwolf@*' -n 30`. Remove with `./install.sh --remove`. Your personal actions file is preserved.
