@MainActor
struct KeyRow {
    let name: String?
    let isCommand: Bool?
    let isShift: Bool?
    let glyph: String?
    let words: String?
    let act: @MainActor (ActionKey) -> Bool?

    init(_ name: String, command: Bool? = false, shift: Bool? = false, glyph: String? = nil, words: String? = nil, act: @escaping @MainActor (ActionKey) -> Bool?) {
        self.name = name
        isCommand = command
        isShift = shift
        self.glyph = glyph
        self.words = words
        self.act = act
    }

    init(_ name: String, command: Bool? = false, shift: Bool? = false, glyph: String? = nil, words: String? = nil, does work: @escaping @MainActor (ActionKey) -> Void) {
        self.init(name, command: command, shift: shift, glyph: glyph, words: words) { key in
            work(key)
            return true
        }
    }

    private init(words: String?, act: @escaping @MainActor (ActionKey) -> Bool?) {
        name = nil
        isCommand = nil
        isShift = nil
        glyph = nil
        self.words = words
        self.act = act
    }

    static func any(_ act: @escaping @MainActor (ActionKey) -> Bool?) -> KeyRow {
        KeyRow(words: nil, act: act)
    }

    static func words(_ words: String) -> KeyRow {
        KeyRow(words: words) { _ in nil }
    }

    func takes(_ key: ActionKey) -> Bool {
        guard let name else { return words == nil }
        return key.name == name && (isCommand ?? key.isCommand) == key.isCommand && (isShift ?? key.isShift) == key.isShift
    }

    var group: HintWords.Group? {
        guard let words else { return nil }
        return HintWords.Group(key: name.map { glyph ?? ActionKey(name: $0, isCommand: isCommand ?? false, isShift: isShift ?? false).label }, words: words)
    }

    var hint: String? {
        group?.text
    }

    static func hint(of rows: [KeyRow]) -> String {
        rows.compactMap(\.hint).joined(separator: "   ")
    }
}
