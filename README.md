# AltGlide

Hold either **Alt** key and slide across the top edge of your touchpad. Lift your finger to open the highlighted shortcut. Release Alt first to cancel.

![AltGlide showing Notes, ChatGPT, Book, Play/Pause and Mute](strip-preview.png)

## Download and install

Sign in to GitHub with an account that has access to this private repository.

### Linux · KDE Plasma

[Download the project ZIP](https://github.com/vedantreddy45/AltGlide/archive/refs/heads/main.zip), extract it and open a terminal in the extracted folder containing `install.sh`. Run the following as your desktop user, including when updating an existing installation.

```sh
bash install.sh
```

The installer checks the device paths and runs tests before asking for sudo. This build targets the configured ELAN touchpad and AT keyboard on KDE with systemd. See the [Linux guide](LINUX.md) for dependencies, device paths, settings and removal.

The updated reader shares the touchpad with KDE to avoid lost release events. The cursor can move during gestures. To pause a running installation, run `systemctl --user stop zincwolf-client`.

### Windows · x64

[Download AltGlide-Windows-x64.zip](https://github.com/vedantreddy45/AltGlide/releases/download/v0.1.0/AltGlide-Windows-x64.zip). Choose **Extract All**, then run **AltGlide.exe**. Double-click the blue A in the system tray to preview the strip.

Requires Windows 10 version 2004 or later or Windows 11 with a Precision Touchpad. The unsigned portable build includes .NET. See the [Windows guide](windows/README.md) for setup, troubleshooting and build instructions.

## Gestures

Keep either Alt key pressed while you move one finger.

| Gesture | Action |
| --- | --- |
| Slide vertically on the left or right edge | Brightness on the left, volume on the right |
| Slide along the bottom | Seek in five-second steps in supported players |
| Draw a circle | Open Camera |
| Draw V | Toggle mute |
| Draw ∧ | Open a terminal |
