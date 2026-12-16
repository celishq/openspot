import Foundation

public struct PanelAlert: Equatable, Identifiable, Sendable {
    public struct Button: Equatable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let isMain: Bool
        public let key: ActionKey?
    }

    public struct Key: Hashable, Sendable {
        let spot: String?
        let id: String
    }

    struct Source: Equatable, Sendable {
        var title: String?
        var detail: String?
        var buttons: [String] = []
        var form: String?
        var view: String?
        var sender: String?
        var key: Key?
        var time: String?
    }

    static let buttonLimit = 3
    static let buttonWord = BlockKind.button.word
    static let ownPrefix = "openspot."
    private static let buttonKeys = ["title", "icon", ViewNode.classKey, ViewNode.parentKey]
    public static let longest: TimeInterval = 86_400
    private static let answerTime = "1h"
    private static let readTime = "24h"
    private static let viewKinds = [BlockKind.text, .number, .picture, .box, .button].map(\.word)
    private static let formKinds = [BlockKind.field.word]

    public private(set) var id = UUID()
    public let key: Key?
    public let sender: String?
    public let title: String
    public let detail: String?
    public let buttons: [Button]
    public private(set) var due: Date
    public let face: AlertFace
    private let hasTime: Bool
    let fields: [TextBlock]

    init(_ source: Source, at now: Date) throws {
        guard let title = source.title, !title.isEmpty else { throw SpotError.fault("An alert needs a `--title`.") }
        let view = try source.view.map { try Self.blocks(in: $0, of: "--view", kinds: Self.viewKinds) }
        let fields = try source.form.map { try Self.blocks(in: $0, of: "--form", kinds: Self.formKinds) } ?? []
        if view != nil, !source.buttons.isEmpty {
            throw SpotError.fault("A `--view` holds its own buttons, such as a `button=ok` block, so leave out `--button`.")
        }
        let pressed = view?.filter { $0.fields.first?.key == Self.buttonWord } ?? source.buttons.map(Self.button)
        try Self.check((view ?? pressed) + fields, buttons: pressed, fields: fields)
        buttons = Self.buttons(of: pressed, isQuestion: Self.isQuestion(fields))
        let time = source.time ?? (buttons.isEmpty ? Self.readTime : Self.answerTime)
        guard let lasts = Manifest.Triggers.age(time), lasts <= Self.longest else {
            throw SpotError.fault("`--timeout` takes a time of up to 24 hours, such as `90s`, `10m` or `2h`: \(time)")
        }
        hasTime = source.time != nil
        due = now.addingTimeInterval(lasts)
        key = source.key
        sender = source.sender
        self.title = title
        detail = source.detail
        self.fields = fields
        face = try view.map(AlertFace.init(own:)) ?? AlertFace(words: source.sender, title: title, detail: source.detail, hasButtons: !buttons.isEmpty)
    }

    private static func blocks(in text: String, of flag: String, kinds: [String]) throws -> [TextBlock] {
        let blocks = Frame.grouping(TextBlock.blocks(in: text))
        guard !blocks.isEmpty else { throw SpotError.fault("`\(flag)` holds no block.") }
        if let other = blocks.first(where: { !kinds.contains($0.fields.first?.key ?? "") || BlockKind.items.holds($0) || BlockKind.peek.holds($0) }) {
            throw SpotError.fault("`\(flag)` can't hold the block `\(other.firstLine)`. It takes \(kinds.map { "`\($0)`" }.joined(separator: ", ")).")
        }
        return blocks
    }

    private static func button(_ word: String) -> TextBlock {
        let parts = word.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        return TextBlock(buttonWord, parts[0], [("title", parts[parts.count - 1])])
    }

    func taking(placeOf old: PanelAlert) -> PanelAlert {
        var next = self
        next.id = old.id
        if !hasTime, waits == old.waits { next.due = old.due }
        return next
    }

    func asksTheSame(as other: PanelAlert) -> Bool {
        id == other.id && sender == other.sender && title == other.title && detail == other.detail && buttons == other.buttons && fields == other.fields
    }

    private static func buttons(of blocks: [TextBlock], isQuestion: Bool) -> [Button] {
        blocks.enumerated().map { place, block in
            let isMain = place == blocks.count - 1
            let id = name(of: block)
            return Button(id: id, title: block.value("title") ?? id, isMain: isMain, key: isMain ? ActionKey(name: "return") : place == 0 && !isQuestion ? ActionKey(name: "backspace") : nil)
        }
    }

    private static func check(_ blocks: [TextBlock], buttons: [TextBlock], fields: [TextBlock]) throws {
        guard buttons.count <= buttonLimit else { throw SpotError.fault("An alert takes up to \(buttonLimit) buttons.") }
        if buttons.isEmpty, !fields.isEmpty { throw SpotError.fault("An alert with a field needs a button, which sends the answer.") }
        for button in buttons {
            if let key = button.fields.dropFirst().first(where: { !buttonKeys.contains($0.key) })?.key {
                throw SpotError.fault("The button \(name(of: button)) of an alert has no key `\(key)`. It takes \(buttonKeys.map { "`\($0)`" }.joined(separator: ", ")).")
            }
        }
        var names: Set<String> = []
        for name in blocks.map(name) where !names.insert(name).inserted {
            throw SpotError.fault("An alert names `\(name)` twice. Give each block its own name.")
        }
        for field in fields {
            let name = name(of: field)
            guard name != buttonWord else { throw SpotError.fault("A field of an alert can't be named `\(buttonWord)`, which names the pressed button.") }
            if isChoice(field), field.children.isEmpty { throw SpotError.fault("The field \(name) of an alert needs options.") }
        }
        if let name = names.first(where: { $0.isEmpty || $0.hasPrefix(ownPrefix) }) {
            throw SpotError.fault("An alert can't name a block `\(name)`.")
        }
    }

    static func name(of block: TextBlock) -> String {
        block.fields.first?.value ?? ""
    }

    static func isChoice(_ field: TextBlock) -> Bool {
        field.value(BlockKind.typeKey)?.contains("choice") == true
    }

    private static func isQuestion(_ fields: [TextBlock]) -> Bool {
        fields.contains { isChoice($0) || $0.flag("required") == true }
    }

    public var waits: Bool {
        !buttons.isEmpty
    }

    public var opens: Bool {
        !fields.isEmpty
    }

    public var isQuestion: Bool {
        Self.isQuestion(fields)
    }

    func answer(pressing button: String, values: [String: String]) -> String {
        let filled = fields.map(Self.name).compactMap { name in values[name].flatMap { $0.isEmpty ? nil : TextBlock.Field(key: name, value: $0) } }
        return TextBlock(fields: [.init(key: Self.buttonWord, value: button)] + filled).text
    }
}
