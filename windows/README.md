# AltGlide for Windows

Hold either Alt key and slide one finger across your touchpad to launch apps and control media.

![AltGlide strip with Book selected](Assets/hud2.png)

## Download and run

For Windows 10 version 2004 or later and Windows 11 on x64, with a Windows Precision Touchpad. This unsigned portable build includes the .NET runtime. **No separate .NET installation is required.**

**Updating from v0.1.0?** Right-click the blue A in the system tray and choose **Exit** before replacing the old executable. Version 0.1.1 fixes a Windows input registration error that could leave the preview working while gestures did nothing.

1. [Download AltGlide-Windows-x64.zip](https://github.com/vedantreddy45/AltGlide/releases/latest/download/AltGlide-Windows-x64.zip) from [Releases](https://github.com/vedantreddy45/AltGlide/releases). The green Code menu downloads source files only.
2. Right-click the ZIP, select **Extract All**, then open the extracted folder.
3. Double-click **AltGlide.exe**. Find the blue A in the system tray, including under hidden icons.
4. Double-click the tray icon to preview the strip. Right-click to pause gestures, choose a Book folder or exit.

To start at login, press **Win+R**, enter `shell:startup` and put a shortcut to the extracted executable in that folder.

## Controls

Hold either **Alt** key before touching the pad with one finger. Slide along the top 16% to highlight a button. Lift your finger while holding Alt to run it. Release Alt first to cancel a pending selection.

| Top strip | Action |
| --- | --- |
| Notes | Open Obsidian if registered, otherwise Notepad |
| ChatGPT | Open the registered ChatGPT app or chatgpt.com |
| Book | Open the first matching AIML\AIML\pdf folder at the root of a local drive, or choose a folder if missing |
| Play/Pause | Send the Windows play/pause key |
| Mute | Toggle system mute |

To override the Book location, right-click the tray icon and select **Choose Book folder**. The app saves the path in `%LOCALAPPDATA%\AltGlide\book.txt`.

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

The tests cover gesture recognition and packet length validation. On Windows they also register for Precision Touchpad input using a message-only window. Hardware gestures, overlay positioning and app integrations require testing on Windows.
