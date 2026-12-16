import Foundation

public struct KeyMap: Equatable, Sendable {
    public struct Place: Equatable, Sendable {
        public let layer: Shortcut.Modifiers
        public let name: String
    }

    public let layers: [Shortcut.Modifiers]
    public let unset: [SettingRow]
    private let owners: [Shortcut.Modifiers: [String: [SettingRow]]]
    private let system: [Shortcut.Modifiers: [String: String]]
    private let clashes: Set<String>
    private let places: [String: Place]

    init(_ rows: [SettingRow] = [], system taken: [TakenKey] = [], clashes: Set<String> = []) {
        var owners: [Shortcut.Modifiers: [String: [SettingRow]]] = [:]
        var places: [String: Place] = [:]
        let keys = rows.filter { $0.kind == .key }
        for row in keys {
            guard let trigger = Trigger(text: row.value ?? ""), let place = Self.place(of: trigger) else { continue }
            owners[place.layer, default: [:]][place.name, default: []].append(row)
            places[row.item] = place
        }
        var system: [Shortcut.Modifiers: [String: String]] = [:]
        for key in taken {
            guard let place = Self.place(of: key.trigger) else { continue }
            system[place.layer, default: [:]][place.name] = key.use
        }
        self.owners = owners
        self.places = places
        self.system = system
        self.clashes = clashes
        unset = keys.filter { ($0.value ?? "").isEmpty && ($0.default ?? "").isEmpty }
        layers = owners.sorted { ($0.value.count, $1.key.rawValue) > ($1.value.count, $0.key.rawValue) }.map(\.key)
    }

    private static func place(of trigger: Trigger) -> Place? {
        switch trigger {
        case .key(let shortcut): Place(layer: shortcut.modifiers, name: shortcut.name)
        case .tap(let modifier): modifier.word.map { Place(layer: [], name: $0) }
        case .shake: nil
        }
    }

    public func owners(of name: String, in layer: Shortcut.Modifiers) -> [SettingRow] {
        owners[layer]?[name] ?? []
    }

    public func place(of item: String) -> Place? {
        places[item]
    }

    public func uses(_ modifier: Shortcut.Modifiers) -> Int {
        places.values.count { $0.layer.contains(modifier) || $0.layer.isEmpty && $0.name == modifier.word }
    }

    public func state(of key: KeyboardKey, in layer: Shortcut.Modifiers) -> KeyState {
        guard let name = key.name else { return .closed("can’t be in a shortcut") }
        if let owner = owners(of: name, in: layer).first {
            let rows = owners(of: name, in: layer)
            return rows.contains { clashes.contains($0.item) } ? .clash(owner) : .used(owner)
        }
        if key.modifier != nil { return .free }
        if let use = system[layer]?[name] { return .closed(use) }
        if !layer.makesShortcut { return .closed("needs ⌃, ⌥ or ⌘") }
        return Self.belongsToApps(layer) ? .closed("belongs to apps") : .free
    }

    public func line(for key: KeyboardKey, in layer: Shortcut.Modifiers) -> KeyLine {
        let state = state(of: key, in: layer)
        if let modifier = key.modifier, state == .free {
            let count = uses(modifier)
            return KeyLine(label: key.label, words: count == 0 ? "has no shortcuts" : count == 1 ? "has 1 shortcut" : "has \(count) shortcuts")
        }
        let label = key.use == .none ? key.label : layer.marks + key.label
        switch state {
        case .used(let owner), .clash(let owner):
            let rows = key.name.map { owners(of: $0, in: layer) } ?? []
            let others = key.name.flatMap { system[layer]?[$0] }.map { [$0] } ?? []
            return KeyLine(label: label, words: (rows.map { $0.isOfApp ? $0.title : "\($0.name) · \($0.title)" } + others).joined(separator: ", "), owner: owner)
        case .closed(let words):
            return KeyLine(label: label, words: words)
        case .free:
            return KeyLine(label: label, words: unset.isEmpty ? "is free" : "is free. Click to choose its action.")
        }
    }

    public func shortcut(of key: KeyboardKey, in layer: Shortcut.Modifiers) -> String? {
        guard case .shortcut(let name) = key.use, state(of: key, in: layer) == .free else { return nil }
        return KeyText(modifiers: layer, name: name).text
    }

    private static func belongsToApps(_ layer: Shortcut.Modifiers) -> Bool {
        layer == .command || layer == [.command, .shift]
    }
}
