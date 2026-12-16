import Foundation

public struct PanelAlert: Equatable, Identifiable, Sendable {
    public struct Button: Equatable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let isMain: Bool
        public let key: ActionKey?
    }

    static let buttonLimit = 3
    static let buttonWord = BlockKind.button.word
    static let ownPrefix = "openspot."
    private static let buttonKeys = ["title"]
    private static let ownButtonKeys = ["title", "icon", ViewNode.classKey, ViewNode.parentKey]
    public static let longest: TimeInterval = 86_400
    private static let answerTime = "1h"
    private static let readTime = "24h"
    private static let drawn = [BlockKind.text, .number, .picture, .box].map(\.word)

    public let id = UUID()
    public let sender: String?
    public let title: String
    public let detail: String?
    public let buttons: [Button]
    public let due: Date
    public let face: AlertFace
    let time: String
    let fields: [TextBlock]

    init(frame: String, sender: String?, time given: String?, at now: Date) throws {
        var written = Frame.grouping(TextBlock.blocks(in: frame))
        guard written.first?.fields.first?.key == RootKey.frame.rawValue else { throw SpotError.fault("An alert starts with `frame=`.") }
        let head = written.removeFirst()
        if let key = head.fields.dropFirst().first(where: { !["title", "detail", ViewNode.classKey].contains($0.key) })?.key {
            throw SpotError.fault("The head of an alert has no key `\(key)`. It takes `title`, `detail` and `class`.")
        }
        guard let title = head.value("title") else { throw SpotError.fault("An alert needs a `title`.") }
        let pressed = written.filter { $0.fields.first?.key == Self.buttonWord }
        let fields = written.filter { $0.fields.first?.key == BlockKind.field.word }
        let blocks = written.filter { Self.drawn.contains($0.fields.first?.key ?? "") && !BlockKind.items.holds($0) && !BlockKind.peek.holds($0) }
        if let other = written.first(where: { !pressed.contains($0) && !fields.contains($0) && !blocks.contains($0) }) {
            throw SpotError.fault("An alert can't show the block `\(other.firstLine)`. It takes \(Self.drawn.map { "`\($0)`" }.joined(separator: ", ")), `field` and `button`.")
        }
        let isOwn = head.value(ViewNode.classKey) != nil
        if !isOwn, let block = blocks.first {
            throw SpotError.fault("The default view of an alert has no place for `\(block.firstLine)`. Give the head a `class` to draw a view of your own.")
        }
        try Self.check(written, buttons: pressed, fields: fields, buttonKeys: isOwn ? Self.ownButtonKeys : Self.buttonKeys)
        buttons = Self.buttons(of: pressed, isQuestion: Self.isQuestion(fields))
        time = given ?? (buttons.isEmpty ? Self.readTime : Self.answerTime)
        guard let lasts = Manifest.Triggers.age(time), lasts <= Self.longest else {
            throw SpotError.fault("`--timeout` takes a time of up to 24 hours, such as `90s`, `10m` or `2h`: \(time)")
        }
        due = now.addingTimeInterval(lasts)
        self.fields = fields
        self.sender = sender
        self.title = title
        detail = head.value("detail")
        guard isOwn else {
            face = AlertFace(words: sender, title: title, detail: detail, hasButtons: !buttons.isEmpty)
            return
        }
        let tree = ViewTree(blocks: written.filter { !fields.contains($0) }, root: head, kinds: BlockKind.all)
        if let fault = tree.faults.first { throw SpotError.fault("In an alert, \(fault).") }
        face = AlertFace(own: tree)
    }

    private static func buttons(of blocks: [TextBlock], isQuestion: Bool) -> [Button] {
        blocks.enumerated().map { place, block in
            let isMain = place == blocks.count - 1
            let id = name(of: block)
            return Button(id: id, title: block.value("title") ?? id, isMain: isMain, key: isMain ? ActionKey(name: "return") : place == 0 && !isQuestion ? ActionKey(name: "backspace") : nil)
        }
    }

    private static func check(_ blocks: [TextBlock], buttons: [TextBlock], fields: [TextBlock], buttonKeys: [String]) throws {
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
