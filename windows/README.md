# AltGlide for Windows

Hold either Alt key and slide one finger across your touchpad to launch apps and control media.

![Default Windows strip with three blank slots, Play/Pause and Mute](https://raw.githubusercontent.com/vedantreddy45/AltGlide/main/windows/Assets/shortcuts.png)

## Download and run

Requires x64 Windows 10 version 2004 or later or Windows 11 with a Precision Touchpad. The unsigned ZIP includes the app runtime. No separate .NET installation is required.

1. If an older copy is running, right-click the blue A in the system tray and choose **Exit**.
2. [Download AltGlide-Windows-x64.zip](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Windows-x64.zip) and select **Extract All**. The green Code menu downloads source only.
3. Open **Dashboard.exe** in the extracted folder. Keep **AltGlide.exe** beside it. Opening the dashboard starts AltGlide if needed.
4. Choose your shortcuts and select **Save changes**. AltGlide stays in the system tray when you close the dashboard.

Opening **AltGlide.exe** also shows the dashboard on first use. After saving, use **AltGlide.exe** to start directly in the tray. To start at login, press **Win+R**, enter `shell:startup` and put a shortcut to **AltGlide.exe** there.

## Customize your strip

Slots 1–3 start blank. Slot 4 is **Play/Pause** and slot 5 is **Mute**. Empty slots never open anything. You can change any slot or leave it empty.

![AltGlide Dashboard showing five slots](https://raw.githubusercontent.com/vedantreddy45/AltGlide/main/windows/Assets/dashboard.png)

Open **Dashboard.exe** again or right-click the blue A and select **Dashboard • Customize shortcuts**. Select a slot, pick one of five actions, then edit the button name.

| Action | What to choose |
| --- | --- |
| Folder | Browse to a folder to open in File Explorer. |
| App | Browse to a trusted Windows executable (.exe) or shortcut (.lnk). |
| Web | Enter a full website address starting with https:// or http://. |
| Mute | Toggle system audio. |
| Play/Pause | Play or pause the current media session. |

**Clear slot** empties one button. **Reset strip** restores the original three blanks and two media controls. **Save changes** applies your edits and previews the strip. **Cancel** keeps your previous settings.

Preferences are stored in `%LOCALAPPDATA%\AltGlide\shortcuts.json` for your Windows account. When upgrading from v0.2, saved folder, app, web and media assignments carry over. Old built-in app presets and direct document actions become blank. The dashboard ignores legacy `book.txt` files. The old settings file stays unchanged until you save.

## Controls

Hold either **Alt** key before touching the pad with one finger. Slide along the top 16% of the pad and lift your finger while holding Alt to run a shortcut. Release Alt first to cancel. Double-click the blue A in the system tray to preview the strip.

| While holding Alt | Action |
| --- | --- |
| Left edge, slide vertically | Adjust built-in display brightness |
| Right edge, slide vertically | Adjust volume |
| Bottom edge, slide horizontally | Seek five seconds per step in a compatible Windows media session |
| Draw a circle in the center | Open Windows Camera |
| Draw V in the center | Toggle mute |
| Draw ∧ in the center | Open Windows Terminal or Command Prompt |

Edge adjustments take effect as you slide. Brightness requires a display with WMI brightness support. Windows can still move the pointer or register taps during a gesture. Alt shortcuts and AltGr remain active.

## Check touchpad detection

Hold Alt and touch the top center of the pad. Release Alt before lifting to cancel. Right-click the tray icon and read the first line.

- **Touchpad detected** means AltGlide has received a touch. Start your slide in the top 16% of the pad.
- **Waiting for Alt + touch** means AltGlide has not seen Alt yet. Try the other Alt key.
- **Alt detected, waiting for touchpad** means AltGlide saw Alt but received no touchpad input while it was held. Check that **Pause gestures** is unchecked and the Precision Touchpad driver is enabled. A mouse cannot provide the required touch coordinates.
- **Input registration failed** means Windows rejected the input request. Check that you launched the latest executable and include the Windows error number if reporting the issue.

## Build from source

Only developers building from source need the .NET 10 SDK. From the `windows` directory, run these commands in PowerShell to test and build `dist\AltGlide-Windows-x64.zip` with both executables. The script uses the .NET Framework compiler included with Windows for the small dashboard launcher.

```powershell
dotnet run --project tests/Tests.csproj
dotnet run --project tests/ui/UI.csproj
.\Publish-Windows.ps1
```

The tests cover gesture recognition, packet length validation, shortcut storage, migration, dashboard editing and invalid destinations. On Windows they also register for Precision Touchpad input using a message-only window. Hardware gestures, overlay positioning and app integrations require testing on Windows.

## Optional Microsoft Store package

The portable ZIP works independently of the Store. [Microsoft signs approved MSIX submissions](https://learn.microsoft.com/en-us/windows/uwp/publish/supported-languages). This does not sign the standalone GitHub download.

1. [Register as an individual developer](https://learn.microsoft.com/en-us/windows/apps/publish/whats-new-individual-developer), verify your identity and reserve an app name in Partner Center.
2. Install the Windows SDK with x64 MakeAppx. In the `windows` directory run the following command. Enter the package identity name, publisher string (including `CN=`) and publisher display name from Partner Center when prompted. Use `-DisplayName` if the reserved app name differs from AltGlide.

```powershell
.\Build-StorePackage.ps1 -PackageVersion 1.0.0.0
```

3. Submit the unsigned MSIX in `dist` to Partner Center for certification. This desktop tray app uses the restricted `runFullTrust` capability for Win32 raw touchpad input and launching user-selected shortcuts. Explain these uses during submission. Increment the Store package version for updates and keep the last component zero.
