// Compiled with the .NET Framework compiler included with supported Windows systems.
// The dashboard itself lives in AltGlide so both entry points share one app and settings file.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Dashboard
{
    [STAThread]
    static void Main()
    {
        string folder=AppDomain.CurrentDomain.BaseDirectory;
        string app=Path.Combine(folder,"AltGlide.exe");
        try
        {
            if(!File.Exists(app)) throw new FileNotFoundException("Extract all files first. Keep Dashboard.exe and AltGlide.exe together.");
            Process.Start(new ProcessStartInfo(app,"--dashboard") { WorkingDirectory=folder,UseShellExecute=false });
        }
        catch(Exception ex)
        {
            MessageBox.Show(ex.Message,"Could not open AltGlide Dashboard",MessageBoxButtons.OK,MessageBoxIcon.Error);
        }
    }
}
