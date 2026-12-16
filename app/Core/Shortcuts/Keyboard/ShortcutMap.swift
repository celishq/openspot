public struct ShortcutMap: Equatable, Sendable {
    public let layers: [Shortcut.Modifiers]
    public let unset: [SettingRow]
    private let taken: TakenKeys

    init(_ rows: [SettingRow] = [], taken: TakenKeys = TakenKeys()) {
        self.taken = taken
        unset = rows.filter { $0.kind == .key && ($0.value ?? "").isEmpty && ($0.default ?? "").isEmpty }
        let counts = Dictionary(taken.all.filter { $0.row != nil }.compactMap(\.trigger.layer).map { ($0, 1) }, uniquingKeysWith: +)
        layers = counts.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }.map(\.key)
    }

    func trigger(of item: String) -> Trigger? {
        taken.key(of: item)?.trigger
    }

    public func count(of modifier: Shortcut.Modifiers) -> Int {
        taken.all.count { $0.row != nil && ($0.trigger == .tap(modifier) || $0.trigger.layer?.contains(modifier) == true) }
    }

    public func use(of key: KeyboardKey, in layer: Shortcut.Modifiers) -> KeyUse {
        if case .none = key.kind { return KeyUse(look: .closed, label: key.label, words: "can’t be in a shortcut") }
        let label = layer.marks + key.label
        let trigger = key.trigger(in: layer)
        let keys = trigger.map(taken.keys) ?? []
        if let trigger, let owner = keys.lazy.compactMap(\.row).first {
            let clashes = keys.contains { key in key.item.flatMap { taken.status(of: trigger, by: $0) }?.isTaken == true }
            return KeyUse(look: clashes ? .clash : .used, label: label, words: keys.map(\.name).joined(separator: ", "), owner: owner)
        }
        if case .modifier(let modifier) = key.kind {
            let count = count(of: modifier)
            return KeyUse(look: .free, label: key.label, words: count == 0 ? "has no shortcuts" : count == 1 ? "has 1 shortcut" : "has \(count) shortcuts")
        }
        guard case .key(let shortcut)? = trigger else { return KeyUse(look: .closed, label: label, words: "needs ⌃ or ⌥") }
        if let system = keys.first { return KeyUse(look: .closed, label: label, words: system.use) }
        if shortcut.isAppKey { return KeyUse(look: .closed, label: label, words: Shortcut.appUse) }
        return KeyUse(look: .free, label: label, words: unset.isEmpty ? "is free" : "is free. Click to choose its action.")
    }
}
