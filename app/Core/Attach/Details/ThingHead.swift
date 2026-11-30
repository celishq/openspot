import Foundation

public struct ThingHead: Hashable, Sendable {
    static let emptySymbol = "tray"
    static let failedSymbol = "exclamationmark.triangle"
    static let reading = "Reading…"

    static let kinds: [BlockKind] = [.text, .number, .series, .picture, .icon]
    public static let variants: Set<Style.Variant> = [.details]

    let blocks: [TextBlock]
    public let tree: ViewTree
    public let room: CGFloat
    public let label: String

    init(_ value: Subject) {
        let facts = ThingFacts(value)
        guard value.details.isEmpty else {
            self.init(label: facts.title, blocks: value.details, room: SpotTokens.detailsHeight(lines: SpotTokens.detailsLineLimit))
            return
        }
        self.init(title: facts.title, caption: facts.caption, picture: facts.picture, titleLines: value.kind == .file ? 1 : SpotTokens.menuHeadTitleLines)
    }

    init?(_ chip: AttachmentChip) {
        switch chip.state {
        case .ready: return nil
        case .unread, .loading: self.init(title: chip.appName.map { "Reading \($0)…" } ?? Self.reading, caption: nil, picture: nil, symbol: AttachmentChip.loadingSymbol)
        case .empty(let words): self.init(title: words, caption: nil, picture: nil, symbol: Self.emptySymbol)
        case .failed(let failure): self.init(title: failure.line, caption: nil, picture: nil, symbol: Self.failedSymbol)
        }
    }

    private init(title: String, caption: String?, picture: String?, symbol: String? = nil, titleLines: Int = SpotTokens.menuHeadTitleLines) {
        func block(_ kind: String, _ id: String, _ fields: [(String, String)]) -> TextBlock {
            TextBlock(fields: [.init(key: kind, value: id)] + fields.map { .init(key: $0.0, value: $0.1) }, firstLine: "\(kind)=\(id)")
        }
        var blocks = [block("frame", "", [("class", "flex-row items-center gap-2")])]
        blocks.append(block("box", "lines", [("class", "flex-col grow")]))
        blocks.append(block("text", "words", [("title", title), ("class", titleLines == 1 ? "truncate" : "line-clamp-\(titleLines)"), ("parent", "lines")]))
        if let caption { blocks.append(block("text", "caption", [("title", caption), ("class", "font-detail text-secondary truncate"), ("parent", "lines")])) }
        if let picture { blocks.append(block("picture", "picture", [("icon", picture), ("class", "size-7 shrink-0 rounded-inner bg-tile overflow-hidden")])) }
        if let symbol { blocks.append(block("icon", "symbol", [("value", symbol), ("class", "text-secondary shrink-0")])) }
        self.init(label: title, blocks: blocks, room: SpotTokens.menuHeadRoom)
    }

    private init(label: String, blocks: [TextBlock], room: CGFloat) {
        self.label = label
        self.blocks = blocks
        self.room = room
        tree = Self.tree(of: blocks).tree
    }

    static func check(_ blocks: [TextBlock]) throws {
        if let fault = tree(of: blocks).errors.first { throw SpotError.fault(fault) }
    }

    private static func tree(of blocks: [TextBlock]) -> Frame {
        Frame(grouped: Frame.grouping(blocks), kinds: kinds)
    }

    public static func == (one: ThingHead, other: ThingHead) -> Bool {
        one.blocks == other.blocks && one.room == other.room && one.label == other.label
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(blocks.map(\.firstLine))
        hasher.combine(label)
    }
}
