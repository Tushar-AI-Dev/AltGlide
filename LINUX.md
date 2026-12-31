# AltGlide for KDE

Hold **Left Alt** or **Right Alt**, touch the top edge of the built-in touchpad, and slide horizontally. The highlighted button follows your finger. Lift your finger while holding Alt to run the action. To cancel, release both Alt keys before lifting. The overlay floats above the bottom panel without taking keyboard focus or intercepting clicks.

## Dashboard

[Download the KDE archive](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Linux-KDE.tar.gz) and extract it. Run `bash install.sh` inside the extracted folder as your desktop user. The installer opens the dashboard at the end of a graphical installation. Open **AltGlide Dashboard** in the KDE application menu to edit it later.

To set up shortcuts before installing, run `/usr/bin/python3 -I dashboard.py` from the extracted directory. The dashboard needs Python 3 and PyQt6 Widgets. It can run without the input service. Touchpad gestures require the service and hardware described below.

The first three slots start empty. The last two are **Play/Pause** and **Mute**. The dashboard uses a lightly translucent background on Wayland and a solid background elsewhere. The example below shows three custom shortcuts alongside the two default media controls.

![KDE dashboard showing the Projects folder selected for editing](docs/linux-dashboard.png)

Select an empty slot and choose an action. To change a shortcut, select its slot and edit the action, button name or destination. The button label updates as you type.

| Action | Destination |
| --- | --- |
| Folder | Browse to a folder to open in the file manager. |
| App | Select a trusted `.desktop` launcher or an executable. |
| Web | Enter an `https://` or `http://` address for your browser. |
| Mute | Toggle KDE output mute. |
| Play/Pause | Control a media player that supports MPRIS. |

**Clear slot** removes a single assignment. **Reset strip** restores the default layout. **Save changes** applies your choices on the next Alt hold. **Cancel** discards edits. An empty slot shows no highlight or confirmation and launches nothing.

![KDE shortcut strip with Play/Pause highlighted](strip-preview.png)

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

The dashboard saves to `~/.config/zincwolf/actions.json` and preserves other gesture bindings. Old personal presets become blank slots. Existing command arrays still run until you change their assignment. An invalid JSON file is left untouched. Back it up and repair the JSON before saving.

If you see four buttons when pressing Alt alone, update the installed reader with `bash install.sh`. The older reader uses its original tap bindings.

## Install and maintain

AltGlide keeps the original `zincwolf` service IDs, socket and settings paths so existing installations keep their bindings.

Run `./install.sh` as your desktop user in this directory. The installer uses sudo for the system socket and restricted sensor service. The KDE client starts at graphical login. The Linux reader still targets specific ELAN touchpad and AT keyboard paths. Check the PAD and KEYBOARD values in `sensor.py` against `/dev/input/by-path/` before installing. The actions require `gio` and Python D-Bus bindings. The overlay uses PyQt6, Qt Quick, Qt Multimedia, Qt SVG and the KDE LayerShell QML module on Wayland. Run `/usr/bin/python3 -I overlay.py --preview` to preview the UI without triggering any action.

The restricted reader uses a kernel filter for the Alt keys and processes touch reports while active. If the kernel cannot filter key events, it polls Alt state every 5 ms. It sends gesture names, button indices, and session checks over a local socket. The KDE client handles actions and display separately from session checks.

Pause with `systemctl --user stop zincwolf-client` and resume with `systemctl --user start zincwolf-client`. For diagnostics use `journalctl --user -u zincwolf-client -n 30` and `sudo journalctl -u 'zincwolf@*' -n 30`. Remove with `./install.sh --remove`. Your personal actions file is preserved.
