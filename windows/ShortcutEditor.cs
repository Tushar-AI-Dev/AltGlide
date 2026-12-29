namespace AltGlide;

internal sealed class ShortcutEditor : Form
{
    static readonly Color Ink=Color.FromArgb(25,35,52), Muted=Color.FromArgb(79,96,119),
        Blue=Color.FromArgb(0,95,184), Pale=Color.FromArgb(236,242,250);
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
        ClientSize=new Size(724,458);
        BackColor=Color.White;
        ForeColor=Ink;
        Font=new Font("Segoe UI",10);
        Add(new Label{Text="Customize your strip",Font=new Font("Segoe UI",16,FontStyle.Bold)},24,16,475,35);
        Add(new Label{Text="Select a slot, then choose an action. Empty slots do nothing.",ForeColor=Muted},26,54,666,25);
        var reset=ButtonAt("Reset strip",572,17,126,34);
        for(int i=0;i<slots.Length;i++)
        {
            int slot=i;
            var button=slots[i]=ButtonAt("",26+i*136,92,128,72);
            button.TextAlign=ContentAlignment.MiddleCenter;
            button.AutoEllipsis=true;
            button.UseMnemonic=false;
            button.Click+=(_,_)=>SelectSlot(slot);
        }
        Add(new Label{Text="Action"},26,191,315,24);
        foreach(var entry in Choices) action.Items.Add(entry.Name);
        Add(action,26,217,318,28);
        Add(new Label{Text="Button name"},366,191,332,24);
        Add(nameBox,366,217,332,28);
        Add(destination,26,262,600,23);
        Add(target,26,287,556,27);
        Style(browse,"Browse…");
        Add(browse,594,285,104,31);
        Add(hint,26,327,672,45);
        hint.ForeColor=Muted;
        Add(new Panel{BackColor=Color.FromArgb(218,226,238)},26,383,672,1);
        Style(clear,"Clear slot");
        Add(clear,26,401,122,38);
        var cancel=ButtonAt("Cancel",451,401,102,38);
        var save=ButtonAt("Save changes",563,401,135,38);
        save.BackColor=Blue;
        save.ForeColor=Color.White;
        save.FlatAppearance.MouseOverBackColor=Color.FromArgb(0,78,156);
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
        return control;
    }

    static void Style(Button button,string text)
    {
        button.Text=text;
        button.FlatStyle=FlatStyle.Flat;
        button.FlatAppearance.BorderSize=0;
        button.BackColor=Pale;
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
            button.BackColor=i==selected?Blue:item.IsAssigned()?Ink:Pale;
            button.ForeColor=i==selected || item.IsAssigned()?Color.White:Muted;
            button.FlatAppearance.MouseOverBackColor=i==selected?Color.FromArgb(0,78,156):
                item.IsAssigned()?Color.FromArgb(50,64,84):Color.FromArgb(219,231,248);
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
