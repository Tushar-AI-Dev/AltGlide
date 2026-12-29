import Foundation

enum ShortcutKind: String, Codable, CaseIterable, Sendable {
    case empty = "Empty"
    case folder = "Folder"
    case app = "App"
    case web = "Web"
    case playPause = "PlayPause"
    case mute = "Mute"
}

struct Shortcut: Codable, Equatable, Sendable {
    static let maxLabel = 18
    static let empty = Shortcut(label: "", kind: .empty)
    var isAssigned: Bool { kind != .empty }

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
        target = try container.decodeIfPresent(String.self, forKey: .target) ?? ""
        switch try container.decode(String.self, forKey: .kind) {
        case "Notes", "TextEdit", "ChatGPT", "Documents": self = .empty
        case "Website": kind = .web
        case "File":
            if target.lowercased().hasSuffix(".app") { kind = .app } else { self = .empty }
        default: kind = try container.decode(ShortcutKind.self, forKey: .kind)
        }
    }

    static func defaults() -> [Shortcut] {
        [
            .empty, .empty, .empty,
            Shortcut(label: "Play/Pause", kind: .playPause),
            Shortcut(label: "Mute", kind: .mute)
        ]
    }

    private static func containsControlCharacters(_ value: String) -> Bool {
        value.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }

    func error(checkExists: Bool) -> String? {
        if !isAssigned { return self == .empty ? nil : "Clear the slot or choose an action." }
        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedLabel.isEmpty || label.count > Self.maxLabel || Self.containsControlCharacters(label) {
            return "Enter a name between 1 and \(Self.maxLabel) characters."
        }
        if Self.containsControlCharacters(target) {
            return "Choose a valid action and destination."
        }

        switch kind {
        case .web:
            guard let components = URLComponents(string: target),
                  let scheme = components.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = components.host, !host.isEmpty,
                  components.user == nil, components.password == nil,
                  URL(string: target) != nil else {
                return "Enter a complete website address starting with https:// or http://."
            }
        case .app, .folder:
            if kind == .app && !target.lowercased().hasSuffix(".app") { return "Choose an application (.app)." }
            guard target.hasPrefix("/") else {
                return "Browse for a destination or enter a full path."
            }
            if checkExists {
                var isDir: ObjCBool = false
                let exists = FileManager.default.fileExists(atPath: target, isDirectory: &isDir)
                if !exists || !isDir.boolValue {
                    return "Destination unavailable. Check the path or choose another shortcut in the dashboard."
                }
            }
        case .empty, .playPause, .mute:
            break
        }

        return nil
    }
}

final class ShortcutStore {
    let directoryURL: URL
    private let fileURL: URL
    private(set) var warning: String?
    private(set) var needsSetup = true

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
        needsSetup = true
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
            needsSetup = false
            return items
        } catch {
            warning = "Could not read shortcuts. Using defaults until you save in the dashboard."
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
        needsSetup = false
    }
}
