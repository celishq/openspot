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

    static let buttonLimit = 3
    static let buttonWord = BlockKind.button.word
    static let ownPrefix = "openspot."
    private static let answerTime: TimeInterval = 3_600
    private static let readTime = Timeout.longest

    public private(set) var id = UUID()
    public let key: Key?
    public let sender: String?
    public let title: String
    public let detail: String?
    public let buttons: [Button]
    public private(set) var due: Date
    public let icon: Icon?
    let view: String?
    let form: String?
    let remote: String?
    let notifies: Bool
    private let hasTime: Bool
    let fields: [TextBlock]

    init(_ source: Source, at now: Date) throws {
        guard let title = source.notice.title, !title.isEmpty else { throw SpotError.fault("An alert needs a `--title`.") }
        let (view, pressed, fields) = try source.blocks()
        buttons = Self.buttons(of: pressed, isQuestion: Self.isQuestion(fields))
        let lasts = try source.notice.lasts()
        hasTime = lasts != nil || source.due != nil
        due = source.due ?? now.addingTimeInterval(lasts ?? (buttons.isEmpty ? Self.readTime : Self.answerTime))
        remote = source.remote
        notifies = source.notifies
        key = source.key
        sender = source.spot?.name ?? source.sender
        self.title = title
        detail = source.notice.detail
        self.fields = fields
        icon = source.icon
        self.view = view == nil ? nil : source.notice.view
        form = fields.isEmpty ? nil : source.form
        if let view, let fault = ViewTree(blocks: view, root: RootKey.block([.init(key: ViewNode.classKey, value: "gap-inner")]), kinds: BlockKind.all).faults.first {
            throw SpotError.fault("In `--view`, \(fault).")
        }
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

    static func id(of text: String) throws -> ID {
        guard let id = UUID(uuidString: text) else { throw SpotError.failed(1, "No alert has the id \(text). Run `openspot alert list` for the ids.") }
        return id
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
