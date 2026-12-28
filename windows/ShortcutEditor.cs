namespace AltGlide;

internal sealed class ShortcutEditor : Form
{
    static readonly Color Ink=Color.FromArgb(27,38,57), Muted=Color.FromArgb(76,91,112),
        Blue=Color.FromArgb(0,95,184), Pale=Color.FromArgb(226,240,255);
    static readonly (ShortcutKind Kind,string Name,string Label,string Hint)[] Choices=
    [
        (ShortcutKind.File,"App or file","File","Choose an app, shortcut or document you trust."),
        (ShortcutKind.Folder,"Folder","Folder","Choose any folder you want to open."),
        (ShortcutKind.Website,"Website","Website","Opens in your default browser. Use an https:// or http:// address."),
        (ShortcutKind.Notes,"Obsidian or Notepad","Notes","Opens Obsidian when registered, otherwise Notepad."),
        (ShortcutKind.Notepad,"Notepad","Notepad","Opens Windows Notepad."),
        (ShortcutKind.ChatGPT,"ChatGPT app or web","ChatGPT","Opens the registered ChatGPT app or chatgpt.com."),
        (ShortcutKind.Documents,"Documents folder","Documents","Opens your Windows Documents folder."),
        (ShortcutKind.PlayPause,"Play or pause media","Play/Pause","Sends the Windows play/pause media key."),
        (ShortcutKind.Mute,"Toggle mute","Mute","Mutes or unmutes your system audio.")
    ];

    public Shortcut[] Items { get; }
    readonly Shortcut[] original;
    readonly ShortcutStore store;
    readonly Button[] slots=new Button[5];
    readonly TextBox nameBox=new(){MaxLength=Shortcut.MaxLabel,AccessibleName="Button name"};
    readonly ComboBox action=new(){DropDownStyle=ComboBoxStyle.DropDownList,AccessibleName="Action"};
    readonly TextBox target=new(){AccessibleName="Destination"};
    readonly Label destination=new(), hint=new();
    readonly Button browse=new();
    int selected;
    bool loading;

    public ShortcutEditor(Shortcut[] shortcuts,ShortcutStore store)
    {
        this.store=store;
        original=shortcuts;
        Items=(Shortcut[])shortcuts.Clone();
        SuspendLayout();
        Text="AltGlide";
        Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        FormBorderStyle=FormBorderStyle.FixedDialog;
        StartPosition=FormStartPosition.CenterScreen;
        MaximizeBox=MinimizeBox=false;
        AutoScaleDimensions=new SizeF(96,96);
        AutoScaleMode=AutoScaleMode.Dpi;
        ClientSize=new Size(704,452);
        BackColor=Color.White;
        ForeColor=Ink;
        Font=new Font("Segoe UI",10);
        Add(new Label{Text="Customize shortcuts",Font=new Font("Segoe UI",16,FontStyle.Bold)},24,16,646,36);
        Add(new Label{Text="Choose a button in left-to-right order, then set what it opens.",ForeColor=Muted},26,55,650,26);
        Add(new Panel{BackColor=Color.FromArgb(225,231,238)},24,92,656,1);
        for(int i=0;i<slots.Length;i++)
        {
            int slot=i;
            var button=slots[i]=ButtonAt("",24,112+i*50,214,44);
            button.TextAlign=ContentAlignment.MiddleLeft;
            button.Padding=new Padding(10,0,2,0);
            button.AutoEllipsis=true;
            button.UseMnemonic=false;
            button.Click+=(_,_)=>SelectSlot(slot);
        }
        Add(new Label{Text="Button name"},268,110,410,23);
        Add(nameBox,268,135,412,27);
        Add(new Label{Text="Action"},268,176,410,23);
        foreach(var entry in Choices) action.Items.Add(entry.Name);
        Add(action,268,201,412,28);
        Add(destination,268,243,410,23);
        Add(target,268,268,310,27);
        Style(browse,"Browse…");
        Add(browse,590,266,90,31);
        Add(hint,268,307,412,54);
        hint.ForeColor=Muted;
        Add(new Panel{BackColor=Color.FromArgb(225,231,238)},24,374,656,1);
        var reset=ButtonAt("Reset this button",24,393,162,38);
        var cancel=ButtonAt("Cancel",429,393,102,38);
        var save=ButtonAt("Save changes",541,393,139,38);
        save.BackColor=Blue;
        save.ForeColor=Color.White;
        save.FlatAppearance.MouseOverBackColor=Color.FromArgb(0,78,156);
        cancel.DialogResult=DialogResult.Cancel;
        AcceptButton=save;
        CancelButton=cancel;
        nameBox.TextChanged+=(_,_)=>Edit();
        target.TextChanged+=(_,_)=>Edit();
        action.SelectedIndexChanged+=(_,_)=>{
            if(loading) return;
            var choice=Choices[action.SelectedIndex];
            string oldLabel=Items[selected].Label;
            bool autoLabel=oldLabel.Length==0 || Choices.Any(c=>c.Label==oldLabel);
            var value=Items[selected] with { Kind=choice.Kind, Label=autoLabel?choice.Label:oldLabel, Target="" };
            Items[selected]=value;
            SelectSlot(selected);
        };
        browse.Click+=(_,_)=>Browse();
        reset.Click+=(_,_)=>{ Items[selected]=Shortcut.Defaults()[selected]; SelectSlot(selected); };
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
        button.BackColor=Color.FromArgb(241,244,248);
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
            slots[i].Text=$"{i+1}     {Items[i].Label}";
            slots[i].BackColor=i==selected?Pale:Color.FromArgb(245,247,250);
            slots[i].ForeColor=i==selected?Blue:Ink;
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
        action.SelectedIndex=Array.FindIndex(Choices,c=>c.Kind==item.Kind);
        target.Text=item.Target;
        bool web=item.Kind==ShortcutKind.Website;
        bool path=item.Kind is ShortcutKind.File or ShortcutKind.Folder;
        destination.Text=web?"Website address":"Destination";
        target.PlaceholderText=web?"https://example.com":"Browse or enter a full path";
        target.Width=(web?action.Right:browse.Left-LogicalToDeviceUnits(12))-target.Left;
        destination.Visible=target.Visible=web||path;
        browse.Visible=path;
        hint.Top=web||path ? target.Bottom+LogicalToDeviceUnits(10) : destination.Top;
        hint.Text=Choices[action.SelectedIndex].Hint;
        RefreshSlots();
        loading=false;
    }

    void Browse()
    {
        if(Items[selected].Kind==ShortcutKind.Folder)
        {
            using var picker=new FolderBrowserDialog{Description="Choose a folder",UseDescriptionForTitle=true};
            if(Directory.Exists(target.Text)) picker.SelectedPath=target.Text;
            if(picker.ShowDialog(this)==DialogResult.OK) target.Text=picker.SelectedPath;
        }
        else
        {
            using var picker=new OpenFileDialog{Title="Choose an app, shortcut or file",DereferenceLinks=false,
                Filter="All files (*.*)|*.*|Apps and shortcuts (*.exe, *.lnk)|*.exe;*.lnk",RestoreDirectory=true};
            if(picker.ShowDialog(this)==DialogResult.OK) target.Text=picker.FileName;
        }
        if(nameBox.Text is "File" or "Folder" && target.Text.Length>0)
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
            MessageBox.Show(this,error,"Check button "+(i+1),MessageBoxButtons.OK,MessageBoxIcon.Warning);
            return;
        }
        try { store.Save(Items); DialogResult=DialogResult.OK; }
        catch(Exception ex) when(ex is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            MessageBox.Show(this,ex.Message,"Could not save shortcuts",MessageBoxButtons.OK,MessageBoxIcon.Error);
        }
    }
}
