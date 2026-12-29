using AltGlide;
using System.Runtime.InteropServices;

int count=0;
void Check(bool ok,string label)
{
    if(!ok) throw new Exception(label);
    count++;
}
for(int i=0;i<5;i++)
    Check(new Stroke(.1+i*.2,.1).Finish()=="Button"+i,"button "+i);
var slide=new Stroke(.1,.05);
slide.Move(.5,.08);
Check(slide.Slot==2,"highlight");
slide.Move(.601,.1);
Check(slide.Slot==2,"jitter");
slide.Move(.9,.1);
Check(slide.Finish()=="Button4","selection");
slide.Move(.9,.4);
Check(slide.Finish()=="","cancel");
var left=new Stroke(.05,.06);
Check(left.Move(.05,.12)==("Brightness",-1) && left.Finish()=="","corner");
Check(new Stroke(.95,.6).Move(.94,.5)==("Volume",2),"volume");
Check(new Stroke(.5,.95).Move(.34,.95)==("Seek",-2),"rewind");
Check(new Stroke(.5,.95).Move(.57,.95)==("Seek",1),"forward");
foreach(int sign in new[]{-1,1})
{
    var circle=new Stroke(.7,.5);
    for(int i=1;i<=48;i++) {
        double a=sign*i*Math.PI/24;
        circle.Move(.5+.2*Math.Cos(a),.5+.25*Math.Sin(a));
    }
    Check(circle.Finish()=="Circle","camera");
    var shape=new Stroke(.3,.5-.15*sign);
    shape.Move(.5,.5+.15*sign);
    shape.Move(.7,.5-.15*sign);
    Check(shape.Finish()==(sign==1?"V":"Caret"),"shape");
}
Check(!RawPad.Valid(16,uint.MaxValue,2),"overflow");
Check(!RawPad.Valid(15,8,2),"truncated");
Check(RawPad.Valid(16,8,2),"batch");
var config=Directory.CreateTempSubdirectory("AltGlideTest-");
try
{
    var store=new ShortcutStore(config.FullName);
    var defaults=store.Load();
    Check(store.NeedsSetup,"open dashboard on first run");
    Check(defaults.Length==5 && defaults.Take(3).All(s=>s==Shortcut.Empty && !s.IsAssigned()),"three empty slots");
    Check(defaults[3].Kind==ShortcutKind.PlayPause && defaults[4].Kind==ShortcutKind.Mute,"media only");
    Check(defaults.All(s=>s.Error(true)==null),"valid defaults");
    Check((Shortcut.Empty with {Target="unexpected"}).Error(false)!=null,"empty has no hidden target");
    string old=Path.Combine(config.FullName,"book.txt");
    File.WriteAllText(old,config.FullName);
    var items=store.Load();
    Check(items.SequenceEqual(defaults),"ignore old machine-specific settings");
    string app=Path.Combine(config.FullName,"test.exe");
    File.WriteAllText(app,"");
    items[0]=new("My app",ShortcutKind.App,app);
    items[1]=new("My link",ShortcutKind.Web,"https://example.org/chat?q=hello%20world");
    items[2]=new("My folder",ShortcutKind.Folder,config.FullName);
    items[3]=new("Music",ShortcutKind.PlayPause);
    items[4]=Shortcut.Empty;
    Check(items.All(s=>s.Error(true)==null),"valid targets");
    store.Save(items);
    Check(new ShortcutStore(config.FullName).Load().SequenceEqual(items),"restore edited shortcuts");
    Check(File.ReadAllText(old)==config.FullName,"legacy file unchanged");
    Check((items[1] with { Label=" " }).Error(false)!=null,"empty name");
    Check((items[1] with { Label=new string('x',Shortcut.MaxLabel+1) }).Error(false)!=null,"long name");
    foreach(string bad in new[]{"example.org","file:///C:/app.exe","javascript:alert(1)","https://","https://a:b@example.org/"})
        Check((items[1] with { Target=bad }).Error(false)!=null,"invalid website "+bad);
    Check((items[0] with {Target="test.exe"}).Error(false)!=null,"relative app");
    Check((items[0] with {Target=old}).Error(true)!=null,"document is not an app");
    Check((items[0] with {Target=config.FullName}).Error(true)!=null,"folder as file");
    Check((items[2] with {Target=old}).Error(true)!=null,"file as folder");
    Check((items[2] with {Target=Path.Combine(config.FullName,"missing")}).Error(true)!=null,"missing folder");
    Check((items[2] with {Kind=(ShortcutKind)1000}).Error(false)!=null,"unknown action");
    var json=Path.Combine(config.FullName,"shortcuts.json");
    string legacy=System.Text.Json.JsonSerializer.Serialize(new[]{
        new{Label="Notes",Kind="Notes",Target=""},
        new{Label="ChatGPT",Kind="ChatGPT",Target=""},
        new{Label="Documents",Kind="Documents",Target=""},
        new{Label="Play/Pause",Kind="PlayPause",Target=""},
        new{Label="Mute",Kind="Mute",Target=""}
    });
    File.WriteAllText(json,legacy);
    Check(store.Load().SequenceEqual(defaults) && store.NeedsSetup && store.Warning==null,"retire old presets");
    Check(File.ReadAllText(json)==legacy,"migration waits for save");
    store.Save(items);
    File.WriteAllText(json,File.ReadAllText(json).Replace("\"App\"","\"File\"").Replace("\"Web\"","\"Website\""));
    Check(store.Load().SequenceEqual(items) && !store.NeedsSetup,"keep user-selected destinations");
    store.Save(defaults);
    Check(store.Load().SequenceEqual(defaults) && !store.NeedsSetup,"empty slots persist without reopening setup");
    foreach(string broken in new[]{"{","null","[]","[null,null,null,null,null]"})
    {
        File.WriteAllText(json,broken);
        Check(store.Load().SequenceEqual(defaults) && store.Warning!=null,"bad config recovery");
        Check(File.ReadAllText(json)==broken,"preserve unreadable config");
    }
    store.Save(defaults);
    Check(store.Load().SequenceEqual(defaults) && store.Warning==null,"save after recovery");
}
finally { config.Delete(true); }
if(OperatingSystem.IsWindows())
{
    // Exercise the actual registration API without a physical touch or visible window.
    nint hwnd=CreateWindowExW(0,"STATIC","",0,0,0,0,0,-3,0,0,0);
    Check(hwnd!=0,"create message-only window");
    try
    {
        var pad=new RawPad();
        Check(pad.Register(hwnd),pad.Status);
    }
    finally { DestroyWindow(hwnd); }
}
Console.WriteLine($"{count} checks passed");

[DllImport("user32",CharSet=CharSet.Unicode,ExactSpelling=true)]
static extern nint CreateWindowExW(uint exStyle,string name,string title,uint style,
    int x,int y,int width,int height,nint parent,nint menu,nint instance,nint parameter);
[DllImport("user32")]
static extern bool DestroyWindow(nint window);
