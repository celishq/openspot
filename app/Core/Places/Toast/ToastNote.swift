import Foundation

public struct ToastNote: Equatable, Sendable, ExpressibleByStringInterpolation {
    static let key = "toast"
    private static let keys: Set = ["title", "detail", "icon", ViewNode.classKey]

    public let id: String?
    public let words: String
    public let face: Face
    public let action: String?
    public let item: String?
    public let kind: ToastKind
    public let fix: Fix?
    public let lasts: TimeInterval?
    let sound: SoundAsk?
    private let source: Source?

    public init(words: String, kind: ToastKind = .confirm, fix: Fix? = nil, id: String? = nil) {
        self.id = id
        self.words = words
        face = .message(ToastLines(words, detail: nil), icon: nil)
        self.kind = kind
        self.fix = fix
        action = nil
        item = nil
        lasts = nil
        sound = nil
        source = nil
    }

    public static func failure(_ words: String, fix: Fix? = nil) -> ToastNote {
        ToastNote(words: words, kind: .failure, fix: fix)
    }

    public static func work(_ words: String, id: String? = nil) -> ToastNote {
        ToastNote(words: words, kind: .work, id: id)
    }

    public init(stringLiteral words: String) {
        self.init(words: words)
    }

    init(_ source: Source, sound: SoundAsk? = nil) throws {
        var blocks = source.view.map { source.pictures.admitted(TextBlock.blocks(in: $0)) } ?? []
        var given: [TextBlock.Field] = []
        if let first = blocks.first, let key = first.fields.first?.key, RootKey.answers.contains(key) {
            guard key == RootKey.frame.rawValue else { throw SpotError.fault("A notification draws a frame, so its first block starts with `frame=`, not `\(key)=`.") }
            if let key = first.fields.dropFirst().map(\.key).first(where: { !Self.keys.contains($0) }) {
                throw SpotError.fault("The head of a notification has no key `\(key)`. It takes \(Self.keys.sorted().map { "`\($0)`" }.joined(separator: ", ")).")
            }
            given = Array(first.fields.dropFirst())
            blocks.removeFirst()
        }
        let flags: [(String, String?)] = [("title", source.title), ("detail", source.detail), ("icon", source.icon.flatMap(source.pictures.admits))]
        for (key, value) in flags {
            guard let value else { continue }
            given.removeAll { $0.key == key }
            given.append(.init(key: key, value: value))
        }
        let head = TextBlock(fields: given)
        let words = Set((source.kinds + BlockKind.lists).map(\.word))
        if let other = blocks.first(where: { !words.contains($0.fields.first?.key ?? "") }) {
            throw SpotError.fault("A notification draws only Openspot's blocks, such as `text`, `number` or `icon`, and your spot's own views: \(other.firstLine)")
        }
        let tree = blocks.isEmpty ? nil : ViewTree(blocks: Frame.grouping(blocks), root: head, kinds: source.kinds, isWritten: true)
        if let fault = tree?.faults.first { throw SpotError.fault("A notification \(fault).") }
        let title = head.value("title") ?? ""
        guard tree != nil || !title.isEmpty else { throw SpotError.fault("A notification needs words to show, or a `--view` to draw.") }
        id = source.id.flatMap { $0.isEmpty ? nil : $0 }
        self.words = title
        let detail = head.value("detail").flatMap { $0.isEmpty ? nil : $0 }
        face = tree.map(Face.view) ?? .message(ToastLines(title, detail: detail), icon: Icon(text: head.value("icon")))
        action = source.action.flatMap { $0.isEmpty ? nil : $0 }
        item = source.item
        guard item == nil || action != nil else { throw SpotError.fault("`--item` of a notification names what its `--action` acts on, so give `--action` too.") }
        guard !source.isWork || !source.isFailure else { throw SpotError.fault("A notification is `--work` or a `--failure`, so give one of them.") }
        kind = source.isWork ? .work : source.isFailure ? .failure : .confirm
        fix = nil
        lasts = try Timeout.seconds(source.timeout)
        self.sound = sound
        self.source = source
    }

    var isSent: Bool { source != nil }

    public var lines: ToastLines {
        if case .message(let lines, _) = face { lines } else { ToastLines(words, detail: nil) }
    }

    func hiding(_ values: FieldValues) -> ToastNote {
        guard let source else { return ToastNote(words: values.hiding(words), kind: kind, fix: fix) }
        return (try? ToastNote(source.hiding(values), sound: sound)) ?? self
    }
}
