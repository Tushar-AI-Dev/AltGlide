using System.ComponentModel;
using System.Drawing.Drawing2D;

namespace AltGlide;

internal static class StudioTheme
{
    internal static readonly Color Base=Color.FromArgb(17,21,30), Card=Color.FromArgb(26,32,44),
        Border=Color.FromArgb(48,59,77), Ink=Color.FromArgb(237,242,250),
        Muted=Color.FromArgb(166,178,197), Accent=Color.FromArgb(130,180,255);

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

internal sealed class StudioCard : Panel
{
    public StudioCard() { SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true); }
    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.SmoothingMode=SmoothingMode.AntiAlias;
        using var path=StudioTheme.Round(new RectangleF(1,1,Width-3,Height-3),16*DeviceDpi/96f);
        using var fill=new SolidBrush(StudioTheme.Card);
        using var pen=new Pen(StudioTheme.Border);
        e.Graphics.FillPath(fill,path);
        e.Graphics.DrawPath(pen,path);
        base.OnPaint(e);
    }
}

internal sealed class StudioSlot : Button
{
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    public int Number { get; init; }
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    public ShortcutKind Kind { get; set; }
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    public string SlotLabel { get; set; }="";
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    public bool Selected { get; set; }
    public StudioSlot()
    {
        SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true);
        Cursor=Cursors.Hand;
    }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g=e.Graphics;
        g.Clear(StudioTheme.Base);
        g.SmoothingMode=SmoothingMode.AntiAlias;
        float scale=DeviceDpi/96f;
        g.ScaleTransform(scale,scale);
        float w=Width/scale, h=Height/scale;
        var r=new RectangleF(1,1,w-2,h-2);
        using var path=StudioTheme.Round(r,13);
        Color top=Selected?Color.FromArgb(53,94,151):Kind==ShortcutKind.Empty?StudioTheme.Card:Color.FromArgb(39,50,67);
        Color bottom=Selected?Color.FromArgb(37,70,111):StudioTheme.Card;
        using var fill=new LinearGradientBrush(r,top,bottom,LinearGradientMode.Vertical);
        using var border=new Pen(Selected?StudioTheme.Accent:Focused?StudioTheme.Muted:StudioTheme.Border,1);
        g.FillPath(fill,path);
        g.DrawPath(border,path);
        using var small=new Font("Segoe UI",10,FontStyle.Regular,GraphicsUnit.Pixel);
        using var icon=new Font("Segoe MDL2 Assets",22,FontStyle.Regular,GraphicsUnit.Pixel);
        using var text=new Font("Segoe UI",13,Selected?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
        using var muted=new SolidBrush(Selected?StudioTheme.Accent:StudioTheme.Muted);
        using var ink=new SolidBrush(Kind==ShortcutKind.Empty&&!Selected?StudioTheme.Muted:StudioTheme.Ink);
        using var center=new StringFormat { Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center,
            Trimming=StringTrimming.EllipsisCharacter,FormatFlags=StringFormatFlags.NoWrap };
        g.DrawString(Number.ToString("00"),small,muted,11,8);
        string glyph=Kind==ShortcutKind.Empty?"\uE710":StripArt.Glyph(Kind);
        g.DrawString(glyph,icon,ink,new RectangleF(0,24,w,28),center);
        g.DrawString(SlotLabel,text,ink,new RectangleF(7,55,w-14,25),center);
    }
    protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
    protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }
}

internal sealed class ShortcutEditor : Form
{
    static readonly Color Pale=Color.FromArgb(37,46,61);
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
    readonly Button browse=new(), clear=new();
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
        ClientSize=new Size(800,530);
        BackColor=StudioTheme.Base;
        ForeColor=StudioTheme.Ink;
        Font=new Font("Segoe UI",10);
        Color Ink=StudioTheme.Ink, Muted=StudioTheme.Muted, Blue=StudioTheme.Accent;
        Label Caption(string text,Color color,float size,FontStyle style,int x,int y,int w,int h)
            =>Add(new Label{Text=text,ForeColor=color,Font=new Font("Segoe UI",size,style),
                BackColor=y>=225 && y<456?StudioTheme.Card:StudioTheme.Base},x,y,w,h);
        Caption("ALTGLIDE  /  DASHBOARD",Blue,9,FontStyle.Bold,30,20,350,20);
        Caption("Shortcut studio",Ink,22,FontStyle.Bold,28,39,440,43);
        var reset=ButtonAt("Reset strip",654,35,116,36);
        Caption("STRIP PREVIEW",Blue,9,FontStyle.Bold,30,94,180,20);
        Caption("Select a slot to edit its action.",Muted,9,FontStyle.Regular,550,94,220,20);
        for(int i=0;i<slots.Length;i++)
        {
            int slot=i;
            var button=slots[i]=Add(new StudioSlot{Number=i+1},30+i*149,119,144,88);
            button.Click+=(_,_)=>SelectSlot(slot);
        }
        var card=Add(new StudioCard{BackColor=StudioTheme.Base},30,225,740,231);
        card.SendToBack();
        Caption("Edit slot",Ink,14,FontStyle.Bold,50,239,350,28).Name="slotHeading";
        Caption("Action",Muted,9,FontStyle.Regular,50,276,330,20);
        Caption("Button name",Muted,9,FontStyle.Regular,414,276,330,20);
        foreach(var entry in Choices) action.Items.Add(entry.Name);
        action.BackColor=nameBox.BackColor=target.BackColor=Color.FromArgb(18,24,35);
        action.ForeColor=nameBox.ForeColor=target.ForeColor=Ink;
        action.FlatStyle=FlatStyle.Flat;
        nameBox.BorderStyle=target.BorderStyle=BorderStyle.FixedSingle;
        Add(action,50,297,340,28);
        Add(nameBox,414,297,336,28);
        destination.ForeColor=Muted;
        destination.BackColor=hint.BackColor=StudioTheme.Card;
        Add(destination,50,339,600,22);
        Add(target,50,363,586,27);
        Style(browse,"Browse…");
        Add(browse,648,360,102,32);
        hint.ForeColor=Muted;
        Add(hint,50,408,690,34);
        Style(clear,"Clear slot");
        Add(clear,30,476,112,36);
        var cancel=ButtonAt("Cancel",538,476,96,36);
        var save=ButtonAt("Save changes",646,476,124,36);
        save.BackColor=Blue;
        save.ForeColor=StudioTheme.Base;
        save.FlatAppearance.MouseOverBackColor=Color.FromArgb(162,199,255);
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

    static void Style(Button button,string text)
    {
        button.Text=text;
        button.FlatStyle=FlatStyle.Flat;
        button.FlatAppearance.BorderSize=0;
        button.BackColor=Pale;
        button.ForeColor=StudioTheme.Ink;
        button.Cursor=Cursors.Hand;
    }

    Button ButtonAt(string text,int x,int y,int w,int h)
    {
        var button=new Button();
        Style(button,text);
        return Add(button,x,y,w,h);
    }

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
        Controls["slotHeading"]!.Text=$"Edit slot {slot+1:00}";
        var item=Items[slot];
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
        hint.Top=web||path ? target.Bottom+LogicalToDeviceUnits(10) : destination.Top;
        hint.Text=action.SelectedIndex<0
            ? "Choose an action above to set up this slot. You can save with any number of slots empty."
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
