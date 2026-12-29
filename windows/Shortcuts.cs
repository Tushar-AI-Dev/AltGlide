using System.Text.Json;
using System.Text.Json.Serialization;

namespace AltGlide;

// Empty is a slot state, never an entry in the action picker.
[JsonConverter(typeof(JsonStringEnumConverter<ShortcutKind>))]
internal enum ShortcutKind { Empty, Folder, App, Web, Mute, PlayPause }

internal sealed record Shortcut(string Label,ShortcutKind Kind,string Target="")
{
    public const int MaxLabel=18;
    public static readonly Shortcut Empty=new("",ShortcutKind.Empty);
    public bool IsAssigned() => Kind!=ShortcutKind.Empty;
    public static Shortcut[] Defaults() =>
    [
        Empty, Empty, Empty,
        new("Play/Pause",ShortcutKind.PlayPause),
        new("Mute",ShortcutKind.Mute)
    ];

    public string? Error(bool checkExists)
    {
        if(!IsAssigned()) return this==Empty ? null : "Clear the slot or choose an action.";
        if(string.IsNullOrWhiteSpace(Label) || Label.Length>MaxLabel || Label.Any(char.IsControl))
            return $"Enter a name between 1 and {MaxLabel} characters.";
        if(!Enum.IsDefined(Kind) || Target==null || Target.Any(char.IsControl))
            return "Choose a valid action and destination.";
        if(Kind==ShortcutKind.Web)
        {
            if(!Uri.TryCreate(Target,UriKind.Absolute,out var uri) ||
               uri.Scheme is not ("http" or "https") || uri.Host.Length==0 ||
               uri.UserInfo.Length>0 || !uri.IsWellFormedOriginalString())
                return "Enter a complete website address starting with https:// or http://.";
        }
        else if(Kind is ShortcutKind.App or ShortcutKind.Folder)
        {
            if(!Path.IsPathFullyQualified(Target)) return "Browse for a destination or enter a full path.";
            if(Kind==ShortcutKind.App && Path.GetExtension(Target).ToLowerInvariant() is not (".exe" or ".lnk"))
                return "Choose an application (.exe) or a Windows shortcut (.lnk).";
            if(checkExists && !(Kind==ShortcutKind.App ? File.Exists(Target) : Directory.Exists(Target)))
                return "Destination unavailable. Check the path in the AltGlide dashboard.";
        }
        return null;
    }
}

internal sealed class ShortcutStore(string directory)
{
    public static ShortcutStore Local() => new(Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"AltGlide"));
    readonly string path=Path.Combine(directory,"shortcuts.json");
    public string? Warning { get; private set; }
    public bool NeedsSetup { get; private set; }

    // Read v0.2 settings without adding its presets back to the action menu.
    sealed record Entry(string Label,string Kind,string Target="");
    Shortcut ReadSlot(Entry entry)
    {
        switch(entry.Kind)
        {
            case "Notes" or "Notepad" or "ChatGPT" or "Documents":
                NeedsSetup=true;
                return Shortcut.Empty;
            case "File":
                if(Path.GetExtension(entry.Target)?.ToLowerInvariant() is ".exe" or ".lnk")
                    return new(entry.Label,ShortcutKind.App,entry.Target);
                NeedsSetup=true;
                return Shortcut.Empty;
            case "Website": return new(entry.Label,ShortcutKind.Web,entry.Target);
            default:
                if(!Enum.TryParse<ShortcutKind>(entry.Kind,out var kind) || kind.ToString()!=entry.Kind)
                    throw new InvalidDataException();
                return new(entry.Label,kind,entry.Target);
        }
    }

    public Shortcut[] Load()
    {
        Warning=null;
        NeedsSetup=true;
        try
        {
            if(!File.Exists(path)) return Shortcut.Defaults();
            var saved=JsonSerializer.Deserialize<Entry[]>(File.ReadAllText(path));
            if(saved is not { Length:5 } || saved.Any(s=>s==null)) throw new InvalidDataException();
            NeedsSetup=false;
            var items=saved.Select(ReadSlot).ToArray();
            if(items.Any(s=>s.Error(false)!=null)) throw new InvalidDataException();
            return items;
        }
        catch(Exception ex) when(ex is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            NeedsSetup=true;
            Warning="Could not read shortcuts. Using defaults until you save in the dashboard.";
            return Shortcut.Defaults();
        }
    }

    public void Save(Shortcut[] items)
    {
        if(items.Length!=5 || items.Any(s=>s.Error(false)!=null)) throw new InvalidDataException("Invalid shortcuts.");
        Directory.CreateDirectory(directory);
        string temp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
        try
        {
            File.WriteAllText(temp,JsonSerializer.Serialize(items,new JsonSerializerOptions{WriteIndented=true}));
            File.Move(temp,path,true);
            Warning=null;
            NeedsSetup=false;
        }
        finally { if(File.Exists(temp)) File.Delete(temp); }
    }
}
