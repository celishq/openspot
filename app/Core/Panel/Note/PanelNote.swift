import Foundation

public struct PanelNote: Equatable, Identifiable, Sendable {
    public struct Button: Equatable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let isMain: Bool
        public let key: ActionKey?
    }

    public static let noSender = "A program"
    static let buttonLimit = 3
    static let questionTime: TimeInterval = 3_600
    static let newsTime: TimeInterval = 86_400
    static let buttonWord = BlockKind.button.word
    static let ownPrefix = "openspot."

    public let id = UUID()
    public let sender: String?
    public let title: String
    public let detail: String?
    public let buttons: [Button]
    public let raised: Date
    public let due: Date
    let fields: [TextBlock]

    init(frame: String, sender: String?, lasts: TimeInterval?, at now: Date) throws {
        var blocks = Frame.grouping(TextBlock.blocks(in: frame))
        guard blocks.first?.fields.first?.key == RootKey.frame.rawValue else { throw SpotError.fault("A note starts with `frame=`.") }
        let head = blocks.removeFirst()
        if let key = head.fields.dropFirst().first(where: { !["title", "detail"].contains($0.key) })?.key {
            throw SpotError.fault("The head of a note has no key `\(key)`. It takes `title` and `detail`.")
        }
        guard let title = head.value("title") else { throw SpotError.fault("A note needs a `title`.") }
        if let other = blocks.first(where: { ![Self.buttonWord, BlockKind.field.word].contains($0.fields.first?.key) }) {
            throw SpotError.fault("A note takes only `button`, `field` and `option` blocks: \(other.firstLine)")
        }
        let pressed = blocks.filter { $0.fields.first?.key == Self.buttonWord }
        fields = blocks.filter { $0.fields.first?.key != Self.buttonWord }
        try Self.check(blocks, buttons: pressed, fields: fields)
        buttons = Self.buttons(of: pressed)
        self.title = title
        detail = head.value("detail")
        self.sender = sender.flatMap { $0.isEmpty ? nil : $0 }
        raised = now
        due = now.addingTimeInterval(lasts ?? (buttons.isEmpty ? Self.newsTime : Self.questionTime))
    }

    private static func buttons(of blocks: [TextBlock]) -> [Button] {
        blocks.enumerated().map { place, block in
            let isMain = place == blocks.count - 1
            let id = name(of: block)
            return Button(id: id, title: block.value("title") ?? id, isMain: isMain, key: isMain ? ActionKey(name: "return") : place == 0 ? ActionKey(name: "backspace") : nil)
        }
    }

    private static func check(_ blocks: [TextBlock], buttons: [TextBlock], fields: [TextBlock]) throws {
        guard buttons.count <= buttonLimit else { throw SpotError.fault("A note takes up to \(buttonLimit) buttons.") }
        if buttons.isEmpty, !fields.isEmpty { throw SpotError.fault("A note with a field needs a button, which sends the answer.") }
        for button in buttons {
            if let key = button.fields.dropFirst().first(where: { $0.key != "title" })?.key {
                throw SpotError.fault("The button \(name(of: button)) of a note has no key `\(key)`. It takes `title`.")
            }
        }
        var names: Set<String> = []
        for name in blocks.map(name) where !names.insert(name).inserted {
            throw SpotError.fault("A note names `\(name)` twice. Give each button and field its own name.")
        }
        for field in fields {
            let name = name(of: field)
            guard name != buttonWord else { throw SpotError.fault("A field of a note can't be named `\(buttonWord)`, which names the pressed button.") }
            if isChoice(field), field.children.isEmpty { throw SpotError.fault("The field \(name) of a note needs options.") }
        }
        if let name = names.first(where: { $0.isEmpty || $0.hasPrefix(ownPrefix) }) {
            throw SpotError.fault("A note can't name a button or a field `\(name)`.")
        }
        if let fault = ViewTree(blocks: blocks, root: nil, kinds: BlockKind.all, isWritten: true).faults.first { throw SpotError.fault("In a note, \(fault).") }
    }

    static func name(of block: TextBlock) -> String {
        block.fields.first?.value ?? ""
    }

    static func isChoice(_ field: TextBlock) -> Bool {
        field.value(BlockKind.typeKey)?.contains("choice") == true
    }

    public var isNews: Bool {
        buttons.isEmpty
    }

    public var opens: Bool {
        !fields.isEmpty
    }

    public var isQuestion: Bool {
        fields.contains { Self.isChoice($0) || $0.flag("required") == true }
    }

    public func timeLeft(at now: Date) -> String {
        let minutes = max(1, Int((due.timeIntervalSince(now) / 60).rounded(.up)))
        return minutes > 60 ? "\(Int((Double(minutes) / 60).rounded(.up))) h left" : "\(minutes) min left"
    }

    func answer(pressing button: String, values: [String: String]) -> String {
        let filled = fields.map(Self.name).compactMap { name in values[name].flatMap { $0.isEmpty ? nil : TextBlock.Field(key: name, value: $0) } }
        return TextBlock(fields: [.init(key: Self.buttonWord, value: button)] + filled).text
    }
}
