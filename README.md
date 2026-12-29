# AltGlide

Hold either **Alt** key and slide across the top edge of your touchpad. Lift your finger to open the highlighted shortcut. Release Alt first to cancel.

All three platforms start with three empty slots, **Play/Pause** and **Mute**. Select a slot in the dashboard and choose **Folder**, **App**, **Web**, **Mute** or **Play/Pause**. **Clear slot** empties one button. **Reset strip** restores the defaults. Save to apply your changes.

![Default Windows strip with three blank slots, Play/Pause and Mute](windows/Assets/shortcuts.png)

## Download and install

### Linux · KDE Plasma

[Download AltGlide-Linux-KDE.tar.gz](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Linux-KDE.tar.gz), extract it and open a terminal in the extracted folder containing `install.sh`. Run the following as your desktop user, including when updating an existing installation.

```sh
bash install.sh
```

After installation, the dashboard opens automatically in your desktop session. Reopen **AltGlide Dashboard** from the application menu, or run `/usr/bin/python3 -I dashboard.py` in the extracted folder to configure shortcuts before installing.

The installer checks the device paths and runs tests before asking for sudo. This build targets the configured ELAN touchpad and AT keyboard on KDE with systemd. See the [Linux guide](LINUX.md) for dependencies, device paths, settings and removal.

The updated reader shares the touchpad with KDE to avoid lost release events. The cursor can move during gestures. To pause a running installation, run `systemctl --user stop zincwolf-client`.

### Windows · x64

[Download AltGlide-Windows-x64.zip](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Windows-x64.zip). The ZIP includes the .NET runtime. **You don't need to install .NET or the SDK.**

If an older version is running, right-click the blue A in the system tray and choose **Exit**. Select **Extract All** on the ZIP and open **Dashboard.exe**. Keep it next to **AltGlide.exe**. The dashboard starts AltGlide for you.

The first three slots start empty. The last two are **Play/Pause** and **Mute**. Choose a slot, select **Folder**, **App**, **Web**, **Mute** or **Play/Pause**, then save. Reopen the dashboard from the extracted folder or the tray menu. Double-click the tray icon to preview the strip.

Requires x64 Windows 10 version 2004 or later or Windows 11 with a Precision Touchpad. The portable build is unsigned. See the [Windows guide](windows/README.md) for troubleshooting and source builds.

### macOS · Apple Silicon & Intel

[Download AltGlide-macOS.dmg](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-macOS.dmg) for macOS 13 or later. Drag **AltGlide** to **Applications** and open it. The dashboard appears on first launch. Reopen it from the **A** menu or by opening the app again.

Hold **Option (⌥)** and slide along the top of your trackpad. The app is ad-hoc signed and not notarized. See the [macOS guide](macos/README.md) for source builds and permissions.

## Gestures

Keep either Alt key pressed while you move one finger.

| Gesture | Action |
| --- | --- |
| Slide vertically on the left or right edge | Brightness on the left, volume on the right |
| Slide along the bottom | Seek in five-second steps in supported players |
| Draw a circle | Open Camera |
| Draw V | Toggle mute |
| Draw ∧ | Open a terminal |
