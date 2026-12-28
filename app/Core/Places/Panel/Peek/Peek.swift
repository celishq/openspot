import Foundation

public struct Peek: Equatable, Sendable {
    public enum Look: Equatable, Sendable {
        case picture(String)
        case file(String)
        case text(String)
        case link(String, host: String?)
        case color(String)
        case video(String)
        case blocks(ViewTree)
    }

    static let kinds: [BlockKind] = [.text, .number, .series, .picture]
    static let words = Set((kinds + [.box]).map(\.word))
    public static let variants: Set<Style.Variant> = [.peek]
    private static let linkWordLines = 5
    static let textLimit = 16 << 10

    public let run: String
    public let look: Look
    public let title: String
    public let caption: String?

    public init?(item: SpotItem) {
        let value = Thing(row: item)
        let look: Look
        if let tree = Self.tree(of: item.peek) {
            look = .blocks(tree)
        } else if case .url(let url) = value?.payload {
            look = .link(url, host: URL(string: url)?.host())
        } else if let color = item.color {
            look = .color(color)
        } else if case .text(let text) = value?.payload {
            look = .text(String(text.prefix(Self.textLimit)))
        } else if let value, case .files(let files) = value.payload, let file = files.paths.first {
            look = switch value.type {
            case .image: .picture(file)
            case .video: .video(file)
            default: .file(file)
            }
        } else {
            return nil
        }
        run = item.run
        self.look = look
        title = item.title
        caption = item.subtitle
    }

    init?(_ source: PeekSource) {
        switch source {
        case .item(let item): self.init(item: item)
        case .field(let id, let title, let blocks):
            guard let tree = Self.tree(of: blocks) else { return nil }
            self.init(run: id, look: .blocks(tree), title: title)
        }
    }

    private init(run: String, look: Look, title: String) {
        self.run = run
        self.look = look
        self.title = title
        caption = nil
    }

    public var wordLines: Int {
        if case .link = look { Self.linkWordLines } else { 1 }
    }

    var isLaidOut: Bool {
        if case .blocks = look { true } else { false }
    }

    var isRead: Bool {
        switch look {
        case .picture, .file, .video: true
        default: false
        }
    }

    static func tree(of blocks: [TextBlock]) -> ViewTree? {
        guard let peek = blocks.first, BlockKind.peek.holds(peek), let id = peek.value(BlockKind.peek.word) else { return nil }
        let root = RootKey.block([.init(key: ViewNode.classKey, value: peek.value(ViewNode.classKey) ?? "gap-inner")])
        let parts = blocks.dropFirst().filter { Self.words.contains($0.fields.first?.key ?? "") }.map { block in
            block.value(ViewNode.parentKey) == id ? TextBlock(fields: block.fields.filter { $0.key != ViewNode.parentKey }, firstLine: block.firstLine) : block
        }
        guard !parts.isEmpty else { return nil }
        let frame = Frame(grouped: [root] + Frame.grouping(Array(parts)), kinds: kinds)
        return frame.errors.isEmpty && frame.tree.faults.isEmpty ? frame.tree : nil
    }
}
