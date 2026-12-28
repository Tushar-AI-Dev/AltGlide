# AltGlide for Windows

Hold either Alt key and slide one finger across your touchpad to launch apps and control media.

![AltGlide strip with Documents selected](https://raw.githubusercontent.com/vedantreddy45/AltGlide/main/windows/Assets/shortcuts.png)

## Download and run

For Windows 10 version 2004 or later and Windows 11 on x64, with a Windows Precision Touchpad. This unsigned portable build includes the .NET runtime. **No separate .NET installation is required.**

**Updating?** Right-click the blue A in the system tray and choose **Exit** before replacing the old executable. An explicitly selected Book folder carries over to the third button. New users get Documents.

1. [Download AltGlide-Windows-x64.zip](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Windows-x64.zip) from [Releases](https://github.com/vedantreddy45/AltGlide/releases). The green Code menu downloads source files only.
2. Right-click the ZIP, select **Extract All**, then open the extracted folder.
3. Double-click **AltGlide.exe**. Find the blue A in the system tray, including under hidden icons.
4. Double-click the tray icon to preview the strip. Right-click to customize shortcuts, pause gestures or exit.

To start at login, press **Win+R**, enter `shell:startup` and put a shortcut to the extracted executable in that folder.

## Customize shortcuts

Right-click the blue A and select **Customize shortcuts**. Select one of the five buttons, choose its action and enter a short name. Choose **Save changes** to apply all edits and preview your strip. **Reset this button** restores one default. **Cancel** discards unsaved edits.

| To open | Choose | Then |
| --- | --- | --- |
| A notes app, PDF or other document | App or file | Browse to a trusted executable, Windows shortcut (.lnk) or file. |
| An AI assistant or other site | Website | Paste a full address such as `https://claude.ai/` and name the button Claude. |
| A project or reading folder | Folder | Browse to the folder. |
| A built-in action | Notepad, Documents folder, a media control or one of the app presets | Edit the label if desired. |

AltGlide stores preferences for your Windows account in `%LOCALAPPDATA%\AltGlide\shortcuts.json`. It reads the old `book.txt` only if there are no saved shortcuts. It no longer scans drives for a PDF folder. The V gesture still toggles mute even if you change the fifth button.

## Controls

Hold either **Alt** key before touching the pad with one finger. Slide along the top 16% to highlight a button. Lift your finger while holding Alt to run it. Release Alt first to cancel a pending selection.

| Default button | Action |
| --- | --- |
| Notes | Open Obsidian if registered, otherwise Notepad |
| ChatGPT | Open the registered ChatGPT app or chatgpt.com |
| Documents | Open your Windows Documents folder |
| Play/Pause | Send the Windows play/pause key |
| Mute | Toggle system mute |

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

Only developers building from source need the .NET 10 SDK. From the `windows` directory, run these commands in PowerShell to test and publish a self-contained x64 executable in `dist`.

```powershell
dotnet run --project tests/Tests.csproj
dotnet publish AltGlide.csproj -c Release -o dist
```

The tests cover gesture recognition, packet length validation, shortcut storage, old Book settings and invalid destinations. On Windows they also register for Precision Touchpad input using a message-only window. Hardware gestures, overlay positioning and app integrations require testing on Windows.

## Optional Microsoft Store package

The portable ZIP works independently of the Store. [Microsoft signs approved MSIX submissions](https://learn.microsoft.com/en-us/windows/uwp/publish/supported-languages). This does not sign the standalone GitHub download.

1. [Register as an individual developer](https://learn.microsoft.com/en-us/windows/apps/publish/whats-new-individual-developer), verify your identity and reserve an app name in Partner Center.
2. Install the Windows SDK with x64 MakeAppx. In the `windows` directory run the following command. Enter the package identity name, publisher string (including `CN=`) and publisher display name from Partner Center when prompted. Use `-DisplayName` if the reserved app name differs from AltGlide.

```powershell
.\Build-StorePackage.ps1 -PackageVersion 1.0.0.0
```

3. Submit the unsigned MSIX in `dist` to Partner Center for certification. This desktop tray app uses the restricted `runFullTrust` capability for Win32 raw touchpad input and launching user-selected shortcuts. Explain these uses during submission. Increment the Store package version for updates and keep the last component zero.
