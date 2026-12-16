import Foundation

public struct SystemKeys: Sendable {
    private static let uses: [Int: String] = [
        27: "moves to the next window of an app", 28: "takes a screenshot", 29: "copies a screenshot", 30: "takes a screenshot of an area", 31: "copies a screenshot of an area",
        32: "opens Mission Control", 33: "shows the windows of an app", 34: "opens Mission Control", 35: "shows the windows of an app",
        51: "moves to the window drawer", 52: "hides or shows the Dock",
        60: "switches to the previous input source", 61: "switches to the next input source", 64: "opens Spotlight", 65: "opens a Finder search",
        79: "moves to the space on the left", 80: "moves to the space on the left", 81: "moves to the space on the right", 82: "moves to the space on the right",
        98: "opens the Help menu", 184: "opens the screenshot tools"
    ]
    private static let defaults: [Int: String] = [
        27: "cmd+`", 28: "shift+cmd+3", 29: "ctrl+shift+cmd+3", 30: "shift+cmd+4", 31: "ctrl+shift+cmd+4",
        32: "ctrl+up", 33: "ctrl+down", 34: "ctrl+shift+up", 35: "ctrl+shift+down", 51: "option+cmd+`", 52: "option+cmd+d",
        64: "cmd+space", 65: "option+cmd+space", 79: "ctrl+left", 80: "ctrl+shift+left", 81: "ctrl+right", 82: "ctrl+shift+right",
        98: "shift+cmd+/", 184: "shift+cmd+5"
    ]
    private static let fixed = [("cmd+tab", "switches to the next app"), ("shift+cmd+tab", "switches to the previous app")]
        .compactMap { text, use in Shortcut(text: text).map { TakenKey(shortcut: $0, use: use) } }
    private static let inputSources: Set<Int> = [60, 61]
    private static let masks: [(mask: Int, modifier: Shortcut.Modifiers)] = [
        (131072, .shift), (262144, .control), (524288, .option), (1048576, .command)
    ]

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func standard(home: URL) -> SystemKeys {
        SystemKeys(url: home.appendingPathComponent("Library/Preferences/com.apple.symbolichotkeys.plist"))
    }

    public func read() -> [TakenKey] {
        let entries = readEntries()
        return Self.uses.sorted { $0.key < $1.key }.compactMap { id, use in
            if let entry = entries[String(id)] { return Self.taken(use: use, entry: entry) }
            return Self.defaults[id].flatMap(Shortcut.init(text:)).map { TakenKey(shortcut: $0, use: use) }
        } + Self.fixed
    }

    private func readEntries() -> [String: Any] {
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else { return [:] }
        return plist["AppleSymbolicHotKeys"] as? [String: Any] ?? [:]
    }

    private static func taken(use: String, entry: Any) -> TakenKey? {
        guard let entry = entry as? [String: Any],
              (entry["enabled"] as? NSNumber)?.boolValue == true,
              let value = entry["value"] as? [String: Any],
              let parameters = value["parameters"] as? [Any], parameters.count >= 3,
              let code = (parameters[1] as? NSNumber)?.intValue,
              let mask = (parameters[2] as? NSNumber)?.intValue,
              code >= 0, code <= Int(UInt32.max) else { return nil }
        let modifiers = masks.reduce(into: Shortcut.Modifiers()) { held, entry in
            if mask & entry.mask != 0 { held.insert(entry.modifier) }
        }
        return Shortcut(code: UInt32(code), modifiers: modifiers).map { TakenKey(shortcut: $0, use: use) }
    }

    public static func switchesInput(_ key: TakenKey) -> Bool {
        inputSources.contains { uses[$0] == key.use }
    }
}
