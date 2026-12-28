# AltGlide

Hold either **Alt** key and slide across the top edge of your touchpad. Lift your finger to open the highlighted shortcut. Release Alt first to cancel.

![Windows shortcuts with Documents selected](windows/Assets/shortcuts.png)

## Download and install

### Linux · KDE Plasma

[Download the project ZIP](https://github.com/vedantreddy45/AltGlide/archive/refs/heads/main.zip), extract it and open a terminal in the extracted folder containing `install.sh`. Run the following as your desktop user, including when updating an existing installation.

```sh
bash install.sh
```

The installer checks the device paths and runs tests before asking for sudo. This build targets the configured ELAN touchpad and AT keyboard on KDE with systemd. See the [Linux guide](LINUX.md) for dependencies, device paths, settings and removal.

The updated reader shares the touchpad with KDE to avoid lost release events. The cursor can move during gestures. To pause a running installation, run `systemctl --user stop zincwolf-client`.

### Windows · x64

[Download AltGlide-Windows-x64.zip](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Windows-x64.zip). The ZIP includes the .NET runtime. **You don't need to install .NET or the SDK.**

If AltGlide is running, right-click the blue A in the system tray and choose **Exit**. Select **Extract All** on the ZIP, then run **AltGlide.exe**. Double-click the tray icon to preview the strip.

Right-click the blue A and select **Customize shortcuts** to rename any of the five buttons and assign an app, file, folder, website or media control. For example, point the second button at your preferred AI assistant and the third at your study folder. Changes apply immediately when you save.

Requires x64 Windows 10 version 2004 or later or Windows 11 with a Precision Touchpad. The portable build is unsigned. See the [Windows guide](windows/README.md) for troubleshooting and source builds.

### macOS · Apple Silicon & Intel

Requires macOS 13 (Ventura) or later with a built-in MacBook trackpad or Magic Trackpad.

```sh
cd macos
./build.sh
open dist/AltGlide.app
```

Hold either **Option (⌥)** key and slide across the top edge of your trackpad. Click the **A** icon in the menu bar to preview the strip, customize all five shortcuts, pause gestures, or quit. See the [macOS guide](macos/README.md) for details, permissions, and tests.

## Gestures

Keep either Alt key pressed while you move one finger.

| Gesture | Action |
| --- | --- |
| Slide vertically on the left or right edge | Brightness on the left, volume on the right |
| Slide along the bottom | Seek in five-second steps in supported players |
| Draw a circle | Open Camera |
| Draw V | Toggle mute |
| Draw ∧ | Open a terminal |
