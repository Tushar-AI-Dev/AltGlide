using System.Runtime.InteropServices;
using System.Drawing.Drawing2D;
namespace AltGlide;

sealed class Overlay : Form
{
    [DllImport("user32")] static extern bool UpdateLayeredWindow(nint hwnd,nint dst,ref Point at,ref Size size,nint src,ref Point origin,int key,ref uint blend,int flags);
    [DllImport("gdi32")] static extern nint CreateCompatibleDC(nint dc);
    [DllImport("gdi32")] static extern nint SelectObject(nint dc,nint bitmap);
    [DllImport("gdi32")] static extern bool DeleteObject(nint bitmap);
    [DllImport("gdi32")] static extern bool DeleteDC(nint dc);
    protected override bool ShowWithoutActivation=>true;
    protected override CreateParams CreateParams {
        get { var p=base.CreateParams; p.ExStyle|=0x080800a0; return p; }
    }
    readonly Dictionary<int,Bitmap> cache=new();
    int last=-1;
    Shortcut[] shortcuts;
    public Overlay(Shortcut[] shortcuts)
    {
        this.shortcuts=shortcuts;
        StartPosition=FormStartPosition.Manual;
        FormBorderStyle=FormBorderStyle.None;
        ShowInTaskbar=false;
        TopMost=true;
        AutoScaleMode=AutoScaleMode.None;
    }
    public void SetShortcuts(Shortcut[] items)
    {
        Display(-1);
        shortcuts=items;
        foreach(var b in cache.Values) b.Dispose();
        cache.Clear();
    }
    public void Display(int index)
    {
        if(index<0) { Hide(); last=-1; return; }
        if(last==index && Visible) return;
        if(!cache.TryGetValue(index,out var art))
        {
            cache[index]=art=StripArt.Draw(shortcuts,index);
        }
        var area=Screen.FromPoint(Cursor.Position).WorkingArea;
        Location=new Point(area.Left,area.Top);
        _=Handle;
        var scale=Math.Min(DeviceDpi/192.0,area.Width/1400.0);
        Size size=new((int)(1400*scale),(int)(300*scale));
        Point at=new(area.Left+(area.Width-size.Width)/2,area.Bottom-size.Height), origin=new();
        using var frame=new Bitmap(size.Width,size.Height,System.Drawing.Imaging.PixelFormat.Format32bppPArgb);
        using(var g=Graphics.FromImage(frame))
        {
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.DrawImage(art,0,0,size.Width,size.Height);
        }
        var dc=CreateCompatibleDC(0);
        var bmp=frame.GetHbitmap(Color.FromArgb(0));
        var old=SelectObject(dc,bmp);
        uint blend=0x01ff0000;
        try {
            if(UpdateLayeredWindow(Handle,0,ref at,ref size,dc,ref origin,0,ref blend,2))
            { last=index; if(!Visible) Show(); }
        }
        finally { SelectObject(dc,old); DeleteObject(bmp); DeleteDC(dc); }
    }
    protected override void Dispose(bool disposing)
    {
        if(disposing) foreach(var b in cache.Values) b.Dispose();
        base.Dispose(disposing);
    }
}
