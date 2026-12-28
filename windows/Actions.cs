using System.Diagnostics;
using System.Management;
using System.Runtime.InteropServices;
using Microsoft.Win32;
using Windows.Media.Control;

namespace AltGlide;

static class Actions
{
    static readonly string Settings=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"AltGlide","book.txt");
    public static void Pick()
    {
        using var picker=new FolderBrowserDialog { Description="Choose your Book folder",UseDescriptionForTitle=true };
        if(picker.ShowDialog()!=DialogResult.OK) return;
        Directory.CreateDirectory(Path.GetDirectoryName(Settings)!);
        File.WriteAllText(Settings,picker.SelectedPath);
    }
    static string? Book()
    {
        if(File.Exists(Settings)) {
            string path=File.ReadAllText(Settings);
            if(Directory.Exists(path)) return path;
            return null;
        }
        return DriveInfo.GetDrives().Where(d=>d.DriveType is DriveType.Fixed or DriveType.Removable)
            .Select(d=>Path.Combine(d.Name,@"AIML\AIML\pdf")).FirstOrDefault(Directory.Exists);
    }
    static void Open(string path) => Process.Start(new ProcessStartInfo(path){UseShellExecute=true});
    static void Launch(string protocol,string uri,string fallback)
    {
        using var key=Registry.ClassesRoot.OpenSubKey(protocol);
        if(key?.GetValue("URL Protocol")!=null) {
            try { Open(uri); return; } catch(System.ComponentModel.Win32Exception) {}
        }
        Open(fallback);
    }
    [DllImport("user32")] static extern void keybd_event(byte key,byte scan,uint flags,nuint extra);
    static void Key(byte key) { keybd_event(key,0,1,0); keybd_event(key,0,3,0); }
    static void Brightness(int steps)
    {
        using var read=new ManagementObjectSearcher(@"root\WMI","SELECT * FROM WmiMonitorBrightness WHERE Active=TRUE");
        using var write=new ManagementObjectSearcher(@"root\WMI","SELECT * FROM WmiMonitorBrightnessMethods WHERE Active=TRUE");
        using var screens=read.Get();
        using var controls=write.Get();
        foreach(ManagementObject screen in screens)
            foreach(ManagementObject control in controls)
                if(Equals(screen["InstanceName"],control["InstanceName"])) {
                    byte level=(byte)Math.Clamp(Convert.ToInt32(screen["CurrentBrightness"])+steps*5,0,100);
                    control.InvokeMethod("WmiSetBrightness",new object[]{0u,level});
                    return;
                }
        throw new InvalidOperationException("Brightness control is unavailable on this display.");
    }
    static async Task Seek(int steps)
    {
        var manager=await GlobalSystemMediaTransportControlsSessionManager.RequestAsync();
        var session=manager.GetCurrentSession() ?? throw new InvalidOperationException("No active Windows media session.");
        var t=session.GetTimelineProperties();
        var playback=session.GetPlaybackInfo();
        if(!playback.Controls.IsPlaybackPositionEnabled) throw new InvalidOperationException("This player doesn't support seeking.");
        double pos=t.Position.TotalSeconds;
        if(playback.PlaybackStatus==GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing)
            pos+=Math.Max(0,(DateTimeOffset.UtcNow-t.LastUpdatedTime).TotalSeconds)*(playback.PlaybackRate??1);
        pos=Math.Clamp(pos+5*steps,t.MinSeekTime.TotalSeconds,t.MaxSeekTime>t.MinSeekTime?t.MaxSeekTime.TotalSeconds:Math.Max(t.EndTime.TotalSeconds,t.MinSeekTime.TotalSeconds));
        if(!await session.TryChangePlaybackPositionAsync(TimeSpan.FromSeconds(pos).Ticks))
            throw new InvalidOperationException("The player declined the seek request.");
    }
    static readonly SemaphoreSlim queue=new(1);
    public static async Task Run(string action,int steps=1)
    {
        await queue.WaitAsync();
        try {
            switch(action)
            {
                case "Button0": Launch("obsidian","obsidian://open","notepad.exe"); break;
                case "Button1": Launch("chatgpt","chatgpt://","https://chatgpt.com/"); break;
                case "Button2":
                    if(await Task.Run(Book) is string path) Open(path); else Pick();
                    break;
                case "Button3": Key(0xb3); break;
                case "Button4": case "V": Key(0xad); break;
                case "Circle": Open("microsoft.windows.camera:"); break;
                case "Caret":
                    string terminal=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),@"Microsoft\WindowsApps\wt.exe");
                    Open(File.Exists(terminal)?terminal:Path.Combine(Environment.SystemDirectory,"cmd.exe")); break;
                case "Seek": await Seek(steps); break;
                case "Volume": for(int i=0;i<Math.Abs(steps);i++) Key((byte)(steps>0?0xaf:0xae)); break;
                case "Brightness": await Task.Run(()=>Brightness(steps)); break;
            }
        } finally { queue.Release(); }
    }
}
