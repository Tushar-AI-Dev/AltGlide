using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
namespace AltGlide;

// The overlay is drawn at 2x resolution, then scaled for the current display.
internal static class StripArt
{
    static GraphicsPath Rounded(Rectangle box,int radius)
    {
        var path=new GraphicsPath();
        int d=2*radius;
        path.AddArc(box.X,box.Y,d,d,180,90);
        path.AddArc(box.Right-d,box.Y,d,d,270,90);
        path.AddArc(box.Right-d,box.Bottom-d,d,d,0,90);
        path.AddArc(box.X,box.Bottom-d,d,d,90,90);
        path.CloseFigure();
        return path;
    }

    static void Panel(Graphics g,Rectangle bounds,int radius,int top,int bottom,int border)
    {
        static Color ColorOf(int rgb)=>Color.FromArgb(255,Color.FromArgb(rgb));
        using var shape=Rounded(bounds,radius);
        using var brush=new LinearGradientBrush(bounds,ColorOf(top),ColorOf(bottom),LinearGradientMode.Vertical);
        using var line=new Pen(ColorOf(border),2);
        g.FillPath(brush,shape);
        g.DrawPath(line,shape);
    }

    internal static string Glyph(ShortcutKind kind)=>kind switch
    {
        ShortcutKind.Empty=>"",
        ShortcutKind.App=>"\uE71D",
        ShortcutKind.Folder=>"\uE8B7",
        ShortcutKind.Web=>"\uE774",
        ShortcutKind.Mute=>"\uE74F",
        ShortcutKind.PlayPause=>"\uE768\uE769",
        _=>"\uE7C3"
    };

    public static Bitmap Draw(Shortcut[] items,int index)
    {
        var art=new Bitmap(1400,300,PixelFormat.Format32bppPArgb);
        using var g=Graphics.FromImage(art);
        g.SmoothingMode=SmoothingMode.AntiAlias;
        g.TextRenderingHint=TextRenderingHint.AntiAliasGridFit;
        using var icon=new Font("Segoe MDL2 Assets",32,FontStyle.Regular,GraphicsUnit.Pixel);
        using var text=new Font("Segoe UI",26,FontStyle.Bold,GraphicsUnit.Pixel);
        using var format=new StringFormat { Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center,
            FormatFlags=StringFormatFlags.NoWrap,Trimming=StringTrimming.EllipsisCharacter };
        if(index<5)
        {
            Panel(g,new Rectangle(61,81,1278,158),40,0x323c4d,0x1b2330,0x718198);
            for(int i=0;i<5;i++)
            {
                int x=75+i*252;
                var bounds=new Rectangle(x,95,242,130);
                if(!items[i].IsAssigned())
                {
                    Panel(g,bounds,30,0x262a35,0x222631,0x3c414e);
                    continue;
                }
                if(index==i) Panel(g,bounds,30,0x557fb9,0x355c94,0x9dc5ff);
                else Panel(g,bounds,30,0x394457,0x293344,0x414d60);
                g.DrawString(Glyph(items[i].Kind),icon,Brushes.White,new Rectangle(x,112,242,51),format);
                g.DrawString(items[i].Label,text,Brushes.White,new Rectangle(x+8,161,226,44),format);
            }
        }
        else
        {
            var active=items[index-5];
            if(!active.IsAssigned()) return art;
            int width=124+(int)Math.Ceiling(g.MeasureString(active.Label,text).Width);
            int x=(1400-width)/2;
            Panel(g,new Rectangle(x,109,width,102),50,0x323c4d,0x1b2330,0x718198);
            using var blue=new SolidBrush(Color.FromArgb(71,120,187));
            g.FillEllipse(blue,x+14,126,68,68);
            using var small=new Font("Segoe MDL2 Assets",24,FontStyle.Regular,GraphicsUnit.Pixel);
            g.DrawString(Glyph(active.Kind),small,Brushes.White,new Rectangle(x+14,126,68,68),format);
            g.DrawString(active.Label,text,Brushes.White,new Rectangle(x+94,109,width-112,102),format);
        }
        return art;
    }
}
