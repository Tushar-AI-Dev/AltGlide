using System.Runtime.InteropServices;

namespace AltGlide;

sealed class Program : Form
{
    [DllImport("user32")] static extern short GetAsyncKeyState(int key);
    static bool Alt => GetAsyncKeyState(0xa4)<0 || GetAsyncKeyState(0xa5)<0;
    readonly RawPad pad=new();
    readonly ShortcutStore store=ShortcutStore.Local();
    readonly Overlay overlay;
    Shortcut[] shortcuts;
    ShortcutEditor? editor;
    readonly NotifyIcon tray=new(){ Text="AltGlide", Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath) };
    readonly System.Windows.Forms.Timer timer=new(){Interval=16};
    readonly ToolStripMenuItem pause=new("Pause gestures"){CheckOnClick=true};
    readonly ToolStripMenuItem status=new("Waiting for Alt + touch"){Enabled=false};
    Stroke? stroke;
    long lastInput,hideAt,nextNotice;
    bool detected;
    const string DashboardEvent=@"Local\AltGlide.OpenDashboard";

    [STAThread]
    static void Main(string[] args)
    {
        using var mutex=new Mutex(true,@"Local\AltGlide",out bool first);
        if(!first)
        {
            // Opening either executable again should focus the current dashboard.
            for(int i=0;i<20;i++)
            {
                if(EventWaitHandle.TryOpenExisting(DashboardEvent,out var signal))
                {
                    using(signal) signal.Set();
                    return;
                }
                Thread.Sleep(50);
            }
            MessageBox.Show("Exit the older AltGlide from its tray menu, then open Dashboard.exe again.","AltGlide");
            return;
        }
        using var openDashboard=new EventWaitHandle(false,EventResetMode.AutoReset,DashboardEvent);
        ApplicationConfiguration.Initialize();
        using var host=new Program(openDashboard,args.Contains("--dashboard"));
        Application.Run();
    }
    Program(EventWaitHandle openDashboard,bool showDashboard)
    {
        shortcuts=store.Load();
        overlay=new Overlay(shortcuts);
        var menu=new ContextMenuStrip();
        menu.Items.Add(status);
        menu.Items.Add("Preview strip",null,(_,_)=>Preview());
        menu.Items.Add("Dashboard • Customize shortcuts…",null,(_,_)=>Customize());
        pause.CheckedChanged+=(_,_)=>{ Cancel(); tray.Text=pause.Checked?"AltGlide (paused)":"AltGlide"; };
        menu.Items.Add(pause);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("Exit",null,(_,_)=>Application.ExitThread());
        tray.ContextMenuStrip=menu;
        tray.DoubleClick+=(_,_)=>Preview();
        tray.Visible=true;
        timer.Tick+=(_,_)=>{
            if(openDashboard.WaitOne(0)) Customize();
            long now=Environment.TickCount64;
            if(!detected && Alt && status.Text=="Waiting for Alt + touch") status.Text="Alt detected, waiting for touchpad";
            if(stroke!=null && (!Alt || now-lastInput>1800)) Cancel();
            if(hideAt!=0 && now>=hideAt) Cancel();
        };
        timer.Start();
        if(!pad.Register(Handle)) { status.Text=pad.Status; Notice(status.Text); }
        else if(store.Warning!=null) Notice(store.Warning);
        else if(!showDashboard && !store.NeedsSetup) Notice("Hold Alt and slide along the top of your touchpad. Right-click the tray icon to customize.");
        if(showDashboard || store.NeedsSetup) BeginInvoke(Customize);
    }
    void Customize()
    {
        if(editor!=null) { editor.Activate(); return; }
        Cancel();
        using var dialog=new ShortcutEditor(shortcuts,store);
        editor=dialog;
        try
        {
            if(dialog.ShowDialog()!=DialogResult.OK) return;
            shortcuts=dialog.Items;
            overlay.SetShortcuts(shortcuts);
            Preview();
        }
        finally { editor=null; }
    }
    void Preview()
    {
        Cancel();
        overlay.Display(Math.Max(0,Array.FindIndex(shortcuts,item=>item.IsAssigned())));
        hideAt=Environment.TickCount64+2500;
    }
    void Notice(string message)
    {
        if(Environment.TickCount64<nextNotice) return;
        nextNotice=Environment.TickCount64+2500;
        tray.ShowBalloonTip(2500,"AltGlide",message,ToolTipIcon.Info);
    }
    void Cancel() { stroke=null; hideAt=0; overlay.Display(-1); }
    async void Execute(string action,int steps=1)
    {
        try { await Actions.Run(action,steps,shortcuts); }
        catch(Exception ex) { if(!IsDisposed) Notice(ex.Message); }
    }
    void Sample(int state,double x,double y)
    {
        if(state<0) { Cancel(); return; }
        if(state==0)
        {
            if(stroke==null) return;
            int button=stroke.Slot;
            string action=stroke.Finish();
            stroke=null;
            if(button>=0 && !shortcuts[button].IsAssigned()) { Cancel(); return; }
            if(button>=0) { overlay.Display(button+5); hideAt=Environment.TickCount64+520; }
            else Cancel();
            if(action!="") BeginInvoke(()=>Execute(action));
            return;
        }
        if(!detected) { status.Text="Touchpad detected"; detected=true; }
        lastInput=Environment.TickCount64;
        hideAt=0;
        stroke??=new(x,y);
        var change=stroke.Move(x,y);
        if(overlay.Visible || stroke.Slot>=0) overlay.Display(stroke.Slot);
        if(change.Steps!=0) BeginInvoke(()=>Execute(change.Action,change.Steps));
    }
    protected override void WndProc(ref Message m)
    {
        if(m.Msg==0xfe) { pad.Reset(); Cancel(); }
        if(m.Msg==0xff && !pause.Checked && editor==null)
        {
            if(Alt)
            {
                pad.Read(m.LParam,Sample);
                if(!detected && status.Text!=pad.Status) status.Text=pad.Status;
            }
            else if(stroke!=null) Cancel();
        }
        base.WndProc(ref m);
    }
    protected override void Dispose(bool disposing)
    {
        if(disposing) { timer.Dispose(); tray.Visible=false; tray.ContextMenuStrip?.Dispose(); tray.Dispose(); overlay.Dispose(); }
        base.Dispose(disposing);
    }
}
