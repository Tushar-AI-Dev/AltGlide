using System.Drawing.Imaging;
namespace AltGlide;

static class DashboardTests
{
    static void Check(bool result,string label)
    {
        if(!result) throw new Exception(label);
        Console.WriteLine("PASS "+label);
    }

    static void Show(ShortcutEditor form)
    {
        form.ShowInTaskbar=false;
        form.StartPosition=FormStartPosition.Manual;
        form.Location=new Point(-8000,-8000);
        form.Show();
        Application.DoEvents();
    }

    static void Click(Form f,string text) => f.Controls.OfType<Button>()
        .Single(b=>b.Text.StartsWith(text,StringComparison.Ordinal)).PerformClick();

    static TextBox Field(Form f,string name) => f.Controls.OfType<TextBox>()
        .Single(t=>t.AccessibleName==name);

    [STAThread]
    static void Main(string[] args)
    {
        ApplicationConfiguration.Initialize();
        var temp=Directory.CreateTempSubdirectory("AltGlideUI-");
        try
        {
            var store=new ShortcutStore(temp.FullName);
            var initial=store.Load();
            using(var f=new ShortcutEditor(initial,store))
            {
                Show(f);
                var actions=f.Controls.OfType<ComboBox>().Single();
                Check(actions.Items.Cast<string>().SequenceEqual(new[]{"Folder","App","Web","Mute","Play/Pause"}),"exact action list");
                Check(actions.SelectedIndex==-1 && !Field(f,"Button name").Enabled,"blank slot has no preset");
                using var strip=StripArt.Draw(initial,3);
                using var inactive=StripArt.Draw(initial,0);
                using var noChip=StripArt.Draw(initial,5);
                Check(noChip.GetPixel(700,160).A==0 && inactive.GetPixel(196,140).B<100,"empty slot has no active highlight or confirmation");
                if(args.Length==1)
                {
                    strip.Save(Path.Combine(args[0],"shortcuts.png"),ImageFormat.Png);
                    using var screenshot=new Bitmap(f.Width,f.Height);
                    f.DrawToBitmap(screenshot,new Rectangle(Point.Empty,screenshot.Size));
                    screenshot.Save(Path.Combine(args[0],"dashboard.png"),ImageFormat.Png);
                }
                actions.SelectedItem="Folder";
                Field(f,"Destination").Text=temp.FullName;
                Click(f,"2\n");
                actions.SelectedItem="App";
                Field(f,"Destination").Text=Application.ExecutablePath;
                Click(f,"3\n");
                actions.SelectedItem="Web";
                Field(f,"Button name").Text="Search";
                Field(f,"Destination").Text="https://example.org/";
                Click(f,"1\n");
                Check(Field(f,"Destination").Text==temp.FullName,"draft retained after switching");
                Click(f,"Save changes");
                Check(f.DialogResult==DialogResult.OK,"save");
            }
            var saved=store.Load();
            Check(saved[0].Kind==ShortcutKind.Folder && saved[1].Kind==ShortcutKind.App &&
                saved[2]==new Shortcut("Search",ShortcutKind.Web,"https://example.org/"),"reopen custom actions");
            using(var f=new ShortcutEditor(saved,store))
            {
                Show(f);
                Click(f,"Reset strip");
                Check(f.Items.SequenceEqual(initial),"reset to three empty buttons and two media actions");
                Click(f,"Cancel");
                Check(saved.SequenceEqual(store.Load()),"cancel preserves settings");
            }
            using(var f=new ShortcutEditor(saved,store))
            {
                Show(f);
                Click(f,"Clear slot");
                Click(f,"Save changes");
                Check(store.Load()[0]==Shortcut.Empty && !store.NeedsSetup,"clear a single slot and save");
            }
        }
        finally { temp.Delete(true); }
    }
}
