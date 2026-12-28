import Foundation

enum ShortcutKind: String, Codable, CaseIterable, Sendable {
    case notes = "Notes"
    case textEdit = "TextEdit"
    case chatGPT = "ChatGPT"
    case documents = "Documents"
    case website = "Website"
    case file = "File"
    case folder = "Folder"
    case playPause = "PlayPause"
    case mute = "Mute"
}

struct Shortcut: Codable, Equatable, Sendable {
    static let maxLabel = 18

    var label: String
    var kind: ShortcutKind
    var target: String

    init(label: String, kind: ShortcutKind, target: String = "") {
        self.label = label
        self.kind = kind
        self.target = target
    }

    enum CodingKeys: String, CodingKey {
        case label
        case kind
        case target
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        label = try container.decode(String.self, forKey: .label)
        kind = try container.decode(ShortcutKind.self, forKey: .kind)
        target = try container.decodeIfPresent(String.self, forKey: .target) ?? ""
    }

    static func defaults() -> [Shortcut] {
        [
            Shortcut(label: "Notes", kind: .notes),
            Shortcut(label: "ChatGPT", kind: .chatGPT),
            Shortcut(label: "Documents", kind: .documents),
            Shortcut(label: "Play/Pause", kind: .playPause),
            Shortcut(label: "Mute", kind: .mute)
        ]
    }

    private static func containsControlCharacters(_ value: String) -> Bool {
        value.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }

    func error(checkExists: Bool) -> String? {
        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedLabel.isEmpty || label.count > Self.maxLabel || Self.containsControlCharacters(label) {
            return "Enter a name between 1 and \(Self.maxLabel) characters."
        }
        if Self.containsControlCharacters(target) {
            return "Choose a valid action and destination."
        }

        switch kind {
        case .website:
            guard let components = URLComponents(string: target),
                  let scheme = components.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = components.host, !host.isEmpty,
                  components.user == nil, components.password == nil,
                  URL(string: target) != nil else {
                return "Enter a complete website address starting with https:// or http://."
            }
        case .file, .folder:
            guard target.hasPrefix("/") else {
                return "Browse for a destination or enter a full path."
            }
            if checkExists {
                var isDir: ObjCBool = false
                let exists = FileManager.default.fileExists(atPath: target, isDirectory: &isDir)
                let valid = kind == .folder ? (exists && isDir.boolValue) : (exists && !isDir.boolValue)
                // On macOS, .app bundles are directories on disk; allow them for File shortcuts.
                let isAppBundle = kind == .file && exists && isDir.boolValue && target.lowercased().hasSuffix(".app")
                if !valid && !isAppBundle {
                    return "Destination unavailable. Check the path or choose another shortcut in Customize shortcuts."
                }
            }
        case .notes, .textEdit, .chatGPT, .documents, .playPause, .mute:
            break
        }

        return nil
    }
}

final class ShortcutStore {
    let directoryURL: URL
    private let fileURL: URL
    private(set) var warning: String?

    init(directoryURL: URL) {
        self.directoryURL = directoryURL
        self.fileURL = directoryURL.appendingPathComponent("shortcuts.json")
    }

    static func local() -> ShortcutStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return ShortcutStore(directoryURL: base.appendingPathComponent("AltGlide", isDirectory: true))
    }

    func load() -> [Shortcut] {
        warning = nil
        let defaults = Shortcut.defaults()
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return defaults
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            let items = try decoder.decode([Shortcut].self, from: data)
            guard items.count == 5, items.allSatisfy({ $0.error(checkExists: false) == nil }) else {
                throw NSError(domain: "AltGlide", code: 1)
            }
            return items
        } catch {
            warning = "Could not read shortcuts. Using defaults until you save in Customize shortcuts."
            return defaults
        }
    }

    func save(_ items: [Shortcut]) throws {
        guard items.count == 5, items.allSatisfy({ $0.error(checkExists: false) == nil }) else {
            throw NSError(domain: "AltGlide", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid shortcuts."])
        }
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(items)
        try data.write(to: fileURL, options: .atomic)
        warning = nil
    }
}
