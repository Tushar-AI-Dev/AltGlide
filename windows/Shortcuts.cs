using System.Text.Json;
using System.Text.Json.Serialization;

namespace AltGlide;

[JsonConverter(typeof(JsonStringEnumConverter<ShortcutKind>))]
internal enum ShortcutKind { Notes, Notepad, ChatGPT, Documents, Website, File, Folder, PlayPause, Mute }

internal sealed record Shortcut(string Label,ShortcutKind Kind,string Target="")
{
    public const int MaxLabel=18;
    public static Shortcut[] Defaults() =>
    [
        new("Notes",ShortcutKind.Notes),
        new("ChatGPT",ShortcutKind.ChatGPT),
        new("Documents",ShortcutKind.Documents),
        new("Play/Pause",ShortcutKind.PlayPause),
        new("Mute",ShortcutKind.Mute)
    ];

    public string? Error(bool checkExists)
    {
        if(string.IsNullOrWhiteSpace(Label) || Label.Length>MaxLabel || Label.Any(char.IsControl))
            return $"Enter a name between 1 and {MaxLabel} characters.";
        if(!Enum.IsDefined(Kind) || Target==null || Target.Any(char.IsControl))
            return "Choose a valid action and destination.";
        if(Kind==ShortcutKind.Website)
        {
            if(!Uri.TryCreate(Target,UriKind.Absolute,out var uri) ||
               uri.Scheme is not ("http" or "https") || uri.Host.Length==0 ||
               uri.UserInfo.Length>0 || !uri.IsWellFormedOriginalString())
                return "Enter a complete website address starting with https:// or http://.";
        }
        else if(Kind is ShortcutKind.File or ShortcutKind.Folder)
        {
            if(!Path.IsPathFullyQualified(Target)) return "Browse for a destination or enter a full path.";
            if(checkExists && !(Kind==ShortcutKind.File ? File.Exists(Target) : Directory.Exists(Target)))
                return "Destination unavailable. Check the path or choose another shortcut in Customize shortcuts.";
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

    public Shortcut[] Load()
    {
        Warning=null;
        var defaults=Shortcut.Defaults();
        try
        {
            if(File.Exists(path))
            {
                var items=JsonSerializer.Deserialize<Shortcut[]>(File.ReadAllText(path));
                if(items is not { Length:5 } || items.Any(s=>s==null || s.Error(false)!=null))
                    throw new InvalidDataException();
                return items;
            }
            string legacy=Path.Combine(directory,"book.txt");
            if(File.Exists(legacy))
            {
                string folder=File.ReadAllText(legacy).Trim();
                if(Path.IsPathFullyQualified(folder))
                    defaults[2]=new("Book",ShortcutKind.Folder,folder);
            }
        }
        catch(Exception ex) when(ex is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            Warning="Could not read shortcuts. Using defaults until you save in Customize shortcuts.";
        }
        return defaults;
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
        }
        finally { if(File.Exists(temp)) File.Delete(temp); }
    }
}
