import Foundation

public struct ThingHead: Hashable, Sendable {
    static let emptySymbol = "tray"
    static let failedSymbol = "exclamationmark.triangle"
    static let reading = "Reading…"

    static let kinds: [BlockKind] = [.text, .number, .series, .picture]
    public static let variants: Set<Style.Variant> = [.attachments]

    let blocks: [TextBlock]
    public let tree: ViewTree
    public let room: CGFloat
    public let label: String
    public let band: (picture: String, height: CGFloat)?

    init(_ value: Thing) {
        let facts = ThingFacts(value)
        guard value.details.isEmpty else {
            self.init(label: facts.title, blocks: value.details, room: SpotTokens.detailsHeight(lines: SpotTokens.detailsLineLimit))
            return
        }
        let wide = facts.spansHead ? facts.picture : nil
        self.init(title: facts.title, caption: facts.caption, picture: wide == nil ? facts.picture : nil, titleLines: value.kind == .file ? 1 : SpotTokens.menuHeadTitleLines, wide: wide, pixels: facts.pixels)
    }

    init?(_ chip: AttachmentChip) {
        switch chip.state {
        case .ready: return nil
        case .unread, .loading: self.init(title: chip.appName.map { "Reading \($0)…" } ?? Self.reading, caption: nil, picture: nil, symbol: AttachmentChip.loadingSymbol)
        case .empty(let words): self.init(title: words, caption: nil, picture: nil, symbol: Self.emptySymbol)
        case .failed(let failure): self.init(title: failure.line, caption: nil, picture: nil, symbol: Self.failedSymbol)
        }
    }

    init(count: Int) {
        self.init(title: "\(count) selected", caption: nil, picture: nil, titleLines: 1)
    }

    private init(title: String, caption: String?, picture: String?, symbol: String? = nil, titleLines: Int = SpotTokens.menuHeadTitleLines, wide: String? = nil, pixels: CGSize? = nil) {
        var blocks = [TextBlock("frame", "", [("class", "flex-row items-center gap-2")])]
        blocks.append(TextBlock("box", "lines", [("class", "flex-col grow")]))
        blocks.append(TextBlock("text", "words", [("value", title), ("class", titleLines == 1 ? "truncate" : "line-clamp-\(titleLines)"), ("parent", "lines")]))
        if let caption, !caption.isEmpty { blocks.append(TextBlock("text", "caption", [("value", caption), ("class", "font-detail text-secondary truncate"), ("parent", "lines")])) }
        if let picture { blocks.append(TextBlock("picture", "picture", [("value", picture), ("class", "size-7 shrink-0 rounded-inner bg-tile overflow-hidden")])) }
        if let symbol { blocks.append(TextBlock("picture", "symbol", [("value", symbol), ("class", "text-secondary shrink-0")])) }
        let band = wide.map { ($0, SpotTokens.menuHeadBandHeight(of: pixels)) }
        self.init(label: title, blocks: blocks, room: SpotTokens.menuHeadRoom + Self.room(of: band), band: band)
    }

    private init(label: String, blocks: [TextBlock], room: CGFloat, band: (picture: String, height: CGFloat)? = nil) {
        self.label = label
        self.band = band
        self.blocks = blocks
        self.room = room
        tree = Self.tree(of: blocks).tree
    }

    public var textHeight: CGFloat {
        SpotTokens.menuHeadContent(room: room) - Self.room(of: band)
    }

    private static func room(of band: (picture: String, height: CGFloat)?) -> CGFloat {
        band.map { $0.height + SpotTokens.menuPadding } ?? 0
    }

    static func check(_ blocks: [TextBlock]) throws {
        if let fault = tree(of: blocks).errors.first { throw SpotError.fault(fault) }
    }

    private static func tree(of blocks: [TextBlock]) -> Frame {
        Frame(grouped: Frame.grouping(blocks), kinds: kinds)
    }

    public static func == (one: ThingHead, other: ThingHead) -> Bool {
        one.blocks == other.blocks && one.room == other.room && one.label == other.label && one.band?.picture == other.band?.picture && one.band?.height == other.band?.height
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(blocks.map(\.firstLine))
        hasher.combine(label)
    }
}
