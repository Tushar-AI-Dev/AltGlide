using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;

namespace AltGlide;

internal static class StudioTheme
{
    internal static readonly Color Paper=Color.FromArgb(252,252,252), Tray=Color.FromArgb(239,239,239),
        Line=Color.FromArgb(220,220,220), Ink=Color.FromArgb(31,31,31), Muted=Color.FromArgb(97,97,97);

    internal static GraphicsPath Round(RectangleF r,float radius)
    {
        var p=new GraphicsPath();
        float d=radius*2;
        p.AddArc(r.X,r.Y,d,d,180,90);
        p.AddArc(r.Right-d,r.Y,d,d,270,90);
        p.AddArc(r.Right-d,r.Bottom-d,d,d,0,90);
        p.AddArc(r.X,r.Bottom-d,d,d,90,90);
        p.CloseFigure();
        return p;
    }
}

internal class StudioButton : Button
{
    internal bool Quiet, Primary;

    public StudioButton()
    {
        SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true);
        Cursor=Cursors.Hand;
        UseMnemonic=false;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g=e.Graphics;
        var scale=DeviceDpi/96f;
        g.SmoothingMode=SmoothingMode.AntiAlias;
        var r=new RectangleF(scale,scale,Width-2*scale,Height-2*scale);
        using var path=StudioTheme.Round(r,r.Height/2);
        bool hover=ClientRectangle.Contains(PointToClient(Cursor.Position));
        Color fillColor=Primary ? hover?Color.FromArgb(54,54,54):StudioTheme.Ink
            : hover ? StudioTheme.Tray : Quiet ? StudioTheme.Paper : Color.White;
        using var fill=new SolidBrush(fillColor);
        g.FillPath(fill,path);
        if((!Quiet && !Primary) || (Focused && ShowFocusCues))
        {
            using var pen=new Pen(Focused && ShowFocusCues ? SystemColors.Highlight : StudioTheme.Line,scale);
            g.DrawPath(pen,path);
        }
        TextRenderer.DrawText(g,Text,Font,ClientRectangle,Primary ? Color.White : Quiet ? StudioTheme.Muted : StudioTheme.Ink,
            TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.NoPrefix);
    }
}

internal sealed class StudioSlot : StudioButton
{
    internal ShortcutKind Kind;
    internal string SlotLabel="";
    internal bool Selected;

    protected override void OnPaint(PaintEventArgs e)
    {
        var g=e.Graphics;
        g.SmoothingMode=SmoothingMode.AntiAlias;
        float scale=DeviceDpi/96f;
        g.ScaleTransform(scale,scale);
        float w=Width/scale, h=Height/scale;
        var box=new RectangleF(1,1,w-2,h-2);
        using var path=StudioTheme.Round(box,18);
        bool hover=ClientRectangle.Contains(PointToClient(Cursor.Position));
        if(Selected || hover)
        {
            using var fill=new LinearGradientBrush(box,Selected?Color.FromArgb(65,65,68):Color.White,
                Selected?StudioTheme.Ink:Color.FromArgb(250,250,250),LinearGradientMode.Vertical);
            g.FillPath(fill,path);
            g.DrawPath(Pens.White,path);
        }
        if(Focused && ShowFocusCues) g.DrawPath(SystemPens.Highlight,path);
        using var icon=new Font("Segoe MDL2 Assets",20,FontStyle.Regular,GraphicsUnit.Pixel);
        using var text=new Font("Segoe UI Semibold",13,FontStyle.Regular,GraphicsUnit.Pixel);
        using var ink=new SolidBrush(Selected?Color.White:Kind==ShortcutKind.Empty?StudioTheme.Muted:StudioTheme.Ink);
        using var center=new StringFormat { Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center,
            Trimming=StringTrimming.EllipsisCharacter,FormatFlags=StringFormatFlags.NoWrap };
        string glyph=Kind==ShortcutKind.Empty?"\uE710":StripArt.Glyph(Kind);
        g.DrawString(glyph,icon,ink,new RectangleF(0,14,w,28),center);
        g.DrawString(SlotLabel,text,ink,new RectangleF(7,44,w-14,24),center);
    }
}

internal sealed class ShortcutEditor : Form
{
    readonly Label heading=new(), actionLabel=new(), nameLabel=new();
    readonly StudioButton[] quickActions=new StudioButton[5];
    bool acrylic;

    [StructLayout(LayoutKind.Sequential)]
    struct Margins { internal int Left, Right, Top, Bottom; }

    [DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr window,int attribute,ref int value,int size);

    [DllImport("dwmapi.dll")]
    static extern int DwmExtendFrameIntoClientArea(IntPtr window,ref Margins margins);

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        acrylic=false;
        if(!OperatingSystem.IsWindowsVersionAtLeast(10,0,22621) || SystemInformation.HighContrast) return;
        const int systemBackdropType=38;
        int transientWindow=3;
        var margins=new Margins { Left=-1, Right=-1, Top=-1, Bottom=-1 };
        acrylic=DwmSetWindowAttribute(Handle,systemBackdropType,ref transientWindow,sizeof(int))==0
            && DwmExtendFrameIntoClientArea(Handle,ref margins)==0;
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        // Only expose the system backdrop around the controls. Text stays on opaque surfaces.
        if(acrylic) e.Graphics.Clear(Color.FromArgb(0,0,0,0));
        else base.OnPaintBackground(e);
        var tray=new Rectangle(LogicalToDeviceUnits(30),LogicalToDeviceUnits(94),LogicalToDeviceUnits(660),LogicalToDeviceUnits(90));
        e.Graphics.SmoothingMode=SmoothingMode.AntiAlias;
        float scale=DeviceDpi/96f;
        if(acrylic)
        {
            using var paper=new SolidBrush(StudioTheme.Paper);
            foreach(var rect in new[]{new RectangleF(12,6,696,79),new RectangleF(12,195,696,260)})
            {
                using var panel=StudioTheme.Round(new RectangleF(rect.X*scale,rect.Y*scale,rect.Width*scale,rect.Height*scale),17*scale);
                e.Graphics.FillPath(paper,panel);
                e.Graphics.DrawPath(Pens.White,panel);
            }
        }
        using var shape=StudioTheme.Round(tray,23*scale);
        using var fill=new SolidBrush(StudioTheme.Tray);
        e.Graphics.FillPath(fill,shape);
        e.Graphics.DrawPath(Pens.White,shape);
    }

    static readonly (ShortcutKind Kind,string Name,string Hint)[] Choices=
    [
        (ShortcutKind.Folder,"Folder","Select a folder to open in File Explorer."),
        (ShortcutKind.App,"App","Select a trusted app (.exe) or Windows shortcut (.lnk)."),
        (ShortcutKind.Web,"Web","Enter a full https:// or http:// address to open in your browser."),
        (ShortcutKind.Mute,"Mute","Toggle system audio on or off."),
        (ShortcutKind.PlayPause,"Play/Pause","Play or pause your current media.")
    ];

    public Shortcut[] Items { get; }
    readonly Shortcut[] original;
    readonly ShortcutStore store;
    readonly Button[] slots=new Button[5];
    readonly TextBox nameBox=new(){MaxLength=Shortcut.MaxLabel,AccessibleName="Button name"};
    readonly ComboBox action=new(){DropDownStyle=ComboBoxStyle.DropDownList,AccessibleName="Action"};
    readonly TextBox target=new(){AccessibleName="Destination"};
    readonly Label destination=new(), hint=new();
    readonly StudioButton browse=new(), clear=new();
    int selected;
    bool loading;

    public ShortcutEditor(Shortcut[] shortcuts,ShortcutStore store)
    {
        this.store=store;
        original=shortcuts;
        Items=(Shortcut[])shortcuts.Clone();
        SuspendLayout();
        Text="AltGlide Dashboard";
        Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        FormBorderStyle=FormBorderStyle.FixedDialog;
        StartPosition=FormStartPosition.CenterScreen;
        MaximizeBox=MinimizeBox=false;
        AutoScaleDimensions=new SizeF(96,96);
        AutoScaleMode=AutoScaleMode.Dpi;
        ClientSize=new Size(720,466);
        DoubleBuffered=true;
        BackColor=StudioTheme.Paper;
        ForeColor=StudioTheme.Ink;
        Font=new Font("Segoe UI",10);
        void Caption(Label label,string value,int x,int y,int width)
        {
            label.Text=value;
            label.ForeColor=StudioTheme.Muted;
            Add(label,x,y,width,22);
        }
        Add(new Label{Text="AltGlide",Font=new Font("Segoe UI",19,FontStyle.Bold)},27,16,430,39);
        Caption(new Label(),"Hold Alt and slide along the top edge of your touchpad.",29,56,544);
        var reset=ButtonAt("Reset strip",596,25,100,34);
        reset.Quiet=true;

        for(int i=0;i<slots.Length;i++)
        {
            int slot=i;
            var button=slots[i]=Add(new StudioSlot{BackColor=StudioTheme.Tray},36+i*130,100,128,78);
            button.Click+=(_,_)=>SelectSlot(slot);
        }

        heading.Font=new Font("Segoe UI Semibold",13);
        Add(heading,28,210,500,30);
        clear.Quiet=true;
        clear.Text="Clear slot";
        Add(clear,602,205,94,34);
        Caption(actionLabel,"Action",29,251,290);
        Caption(nameLabel,"Button name",369,251,300);
        foreach(var entry in Choices) action.Items.Add(entry.Name);
        action.BackColor=nameBox.BackColor=target.BackColor=Color.White;
        action.ForeColor=nameBox.ForeColor=target.ForeColor=StudioTheme.Ink;
        action.FlatStyle=FlatStyle.System;
        Add(action,30,275,320,30);
        Add(nameBox,370,275,320,30);
        Caption(destination,"Destination",29,318,610);
        Add(target,30,342,547,30);
        browse.Text="Browse…";
        Add(browse,589,337,101,35);
        Caption(hint,"",29,250,659);
        for(int i=0;i<Choices.Length;i++)
        {
            int choice=i;
            var b=quickActions[i]=ButtonAt(Choices[i].Name,30+i*134,296,124,42);
            b.Click+=(_,_)=>{
                action.SelectedIndex=choice;
                (target.Visible?target:nameBox).Focus();
            };
        }
        Add(new Panel{BackColor=StudioTheme.Line},30,395,660,1);
        var cancel=ButtonAt("Cancel",461,411,86,37);
        cancel.Quiet=true;
        var save=ButtonAt("Save changes",556,411,134,37);
        save.Primary=true;
        save.Font=new Font("Segoe UI Semibold",10);
        cancel.DialogResult=DialogResult.Cancel;
        AcceptButton=save;
        CancelButton=cancel;
        nameBox.TextChanged+=(_,_)=>Edit();
        target.TextChanged+=(_,_)=>Edit();
        action.SelectedIndexChanged+=(_,_)=>{
            if(loading || action.SelectedIndex<0) return;
            var choice=Choices[action.SelectedIndex];
            var previous=Items[selected];
            bool automatic=previous.Label.Length==0 || Choices.Any(c=>c.Name==previous.Label);
            Items[selected]=new Shortcut(automatic?choice.Name:previous.Label,choice.Kind);
            SelectSlot(selected);
        };
        browse.Click+=(_,_)=>Browse();
        reset.Click+=(_,_)=>{ Shortcut.Defaults().CopyTo(Items,0); SelectSlot(0); };
        clear.Click+=(_,_)=>{ Items[selected]=Shortcut.Empty; SelectSlot(selected); };
        save.Click+=(_,_)=>Save();
        SelectSlot(0);
        ResumeLayout(true);
    }

    T Add<T>(T control,int x,int y,int w,int h) where T:Control
    {
        control.SetBounds(x,y,w,h);
        Controls.Add(control);
        control.BringToFront();
        return control;
    }

    StudioButton ButtonAt(string text,int x,int y,int w,int h)
        =>Add(new StudioButton{ Text=text },x,y,w,h);

    void RefreshSlots()
    {
        for(int i=0;i<slots.Length;i++)
        {
            var button=slots[i];
            var item=Items[i];
            var label=item.IsAssigned()?item.Label:"Empty";
            button.Text=$"{i+1}\n{label}";
            button.AccessibleName=$"Slot {i+1}, {label}";
            if(button is StudioSlot tile)
            {
                tile.Kind=item.Kind;
                tile.SlotLabel=label;
                tile.Selected=i==selected;
                tile.Invalidate();
            }
        }
    }

    void Edit()
    {
        if(loading) return;
        Items[selected]=Items[selected] with {Label=nameBox.Text.Trim(),Target=target.Text.Trim()};
        RefreshSlots();
    }

    void SelectSlot(int slot)
    {
        loading=true;
        selected=slot;

        var item=Items[slot];
        bool assigned=item.IsAssigned();
        heading.Text=assigned?$"Edit slot {slot+1}":$"Add a shortcut to slot {slot+1}";
        actionLabel.Visible=nameLabel.Visible=action.Visible=nameBox.Visible=clear.Visible=assigned;
        foreach(var button in quickActions) button.Visible=!assigned;
        nameBox.Text=item.Label;
        nameBox.Enabled=clear.Enabled=item.IsAssigned();
        action.SelectedIndex=Array.FindIndex(Choices,c=>c.Kind==item.Kind);
        target.Text=item.Target;
        bool web=item.Kind==ShortcutKind.Web;
        bool path=item.Kind is ShortcutKind.App or ShortcutKind.Folder;
        destination.Text=web?"Website address":"Destination";
        target.PlaceholderText=web?"https://example.com":"Browse or enter a full path";
        target.Width=(web?nameBox.Right:browse.Left-LogicalToDeviceUnits(12))-target.Left;
        destination.Visible=target.Visible=web||path;
        browse.Visible=path;
        hint.Visible=!(web||path);
        hint.Top=assigned?destination.Top:actionLabel.Top;
        hint.Text=action.SelectedIndex<0
            ? "Choose what happens when you lift your finger."
            : Choices[action.SelectedIndex].Hint;
        RefreshSlots();
        loading=false;
    }

    void Browse()
    {
        if(Items[selected].Kind==ShortcutKind.Folder)
        {
            using var picker=new FolderBrowserDialog{Description="Choose a folder",UseDescriptionForTitle=true};
            if(Directory.Exists(target.Text)) picker.SelectedPath=target.Text;
            if(picker.ShowDialog(this)!=DialogResult.OK) return;
            target.Text=picker.SelectedPath;
        }
        else
        {
            using var picker=new OpenFileDialog{Title="Choose an app or Windows shortcut",DereferenceLinks=false,
                Filter="Apps and shortcuts (*.exe, *.lnk)|*.exe;*.lnk",RestoreDirectory=true};
            if(picker.ShowDialog(this)!=DialogResult.OK) return;
            target.Text=picker.FileName;
        }
        if(nameBox.Text is "App" or "Folder")
        {
            var label=Items[selected].Kind==ShortcutKind.Folder
                ? Path.GetFileName(Path.TrimEndingDirectorySeparator(target.Text))
                : Path.GetFileNameWithoutExtension(target.Text);
            if(label.Length is >0 and <=Shortcut.MaxLabel) nameBox.Text=label;
        }
    }

    void Save()
    {
        for(int i=0;i<Items.Length;i++)
        {
            if(Items[i].Error(Items[i]!=original[i]) is not string error) continue;
            SelectSlot(i);
            MessageBox.Show(this,error,"Check slot "+(i+1),MessageBoxButtons.OK,MessageBoxIcon.Warning);
            return;
        }
        try { store.Save(Items); DialogResult=DialogResult.OK; }
        catch(Exception ex) when(ex is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            MessageBox.Show(this,ex.Message,"Could not save shortcuts",MessageBoxButtons.OK,MessageBoxIcon.Error);
        }
    }
}
