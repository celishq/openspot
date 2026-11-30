import Foundation

public struct AttachmentDetails: Hashable, Sendable {
    static let excerptLimit = 280
    static let audioSymbol = "waveform"
    static let emptySymbol = "tray"
    static let failedSymbol = "exclamationmark.triangle"
    static let reading = "Reading…"

    static let kinds: [BlockKind] = [.text, .number, .series, .picture, .icon]
    public static let variants: Set<Style.Variant> = [.details]

    let blocks: [TextBlock]
    public let tree: ViewTree
    public let room: CGFloat
    public let label: String

    public init(_ value: Subject, width: CGFloat = SpotTokens.detailsWidth) {
        let text: String
        let caption: String
        switch value.payload {
        case .url(let url):
            text = value.title ?? url
            caption = URL(string: url)?.host() ?? url
        case .text(let words):
            text = String(words.prefix(Self.excerptLimit)).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            caption = value.title ?? "Text"
        case .files(let files):
            let names = files.paths.map { ($0 as NSString).lastPathComponent }
            let folder = (((files.paths.first ?? "") as NSString).deletingLastPathComponent as NSString).lastPathComponent
            text = value.title ?? names.joined(separator: ", ")
            caption = names.count == 1 ? folder : "\(names.count) files in \(folder)"
        }
        label = text.isEmpty ? caption : text
        if !value.details.isEmpty {
            blocks = value.details
            room = SpotTokens.detailsHeight(lines: SpotTokens.detailsLineLimit)
        } else {
            let picture = Self.picture(of: value)
            blocks = Self.blocks(text: text, caption: caption, symbol: value.kind.captionSymbol, picture: picture)
            room = SpotTokens.detailsHeight(lines: SpotTokens.detailsLines(of: text, besidePicture: picture != nil, width: width))
        }
        tree = Self.tree(of: blocks).tree
    }

    public init?(state chip: AttachmentChip, width: CGFloat = SpotTokens.detailsWidth) {
        switch chip.state {
        case .ready: return nil
        case .unread, .loading: self.init(caption: chip.appName.map { "Reading \($0)…" } ?? Self.reading, symbol: AttachmentChip.loadingSymbol, width: width)
        case .empty(let words): self.init(caption: words, symbol: Self.emptySymbol, width: width)
        case .failed(let failure): self.init(caption: failure.line, symbol: Self.failedSymbol, width: width)
        }
    }

    private init(caption: String, symbol: String, width: CGFloat) {
        label = caption
        room = SpotTokens.detailsHeight(lines: 0, captionLines: min(SpotTokens.detailsCaptionLineLimit, SpotTokens.detailsCaptionLines(of: caption, width: width)))
        blocks = Self.blocks(text: "", caption: caption, symbol: symbol, picture: nil, wraps: true)
        tree = Self.tree(of: blocks).tree
    }

    static func check(_ blocks: [TextBlock]) throws {
        if let fault = tree(of: blocks).errors.first { throw SpotError.fault(fault) }
    }

    private static func tree(of blocks: [TextBlock]) -> Frame {
        Frame(grouped: Frame.grouping(blocks), kinds: kinds)
    }

    public static func == (one: AttachmentDetails, other: AttachmentDetails) -> Bool {
        one.blocks == other.blocks && one.room == other.room && one.label == other.label
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(blocks.map(\.firstLine))
        hasher.combine(label)
    }

    private static func picture(of value: Subject) -> String? {
        if let thumbnail = value.copy?.thumbnail { return thumbnail.path }
        guard case .files(let files) = value.payload, let path = files.paths.first, value.copy == nil else { return nil }
        return Subject.ContentType(ofPath: path) == .audio ? audioSymbol : path
    }

    private static func blocks(text: String, caption: String, symbol: String, picture: String?, wraps: Bool = false) -> [TextBlock] {
        func block(_ kind: String, _ id: String, _ fields: [(String, String)]) -> TextBlock {
            TextBlock(fields: [.init(key: kind, value: id)] + fields.map { .init(key: $0.0, value: $0.1) }, firstLine: "\(kind)=\(id)")
        }
        var blocks = [block("frame", "", [("class", "flex-row items-start gap-2")])]
        blocks.append(block("box", "mark", [("class", "w-9 shrink-0 flex-row justify-center")]))
        if let picture {
            blocks.append(block("picture", "picture", [("icon", picture), ("class", "size-8 shrink-0 rounded-inner bg-tile overflow-hidden"), ("parent", "mark")]))
        } else {
            blocks.append(block("icon", "symbol", [("value", symbol), ("class", "text-secondary"), ("parent", "mark")]))
        }
        blocks.append(block("box", "lines", [("class", "flex-col grow")]))
        blocks.append(block("text", "caption", [("title", caption)] + (picture == nil ? [] : [("icon", symbol)]) + [("class", "font-detail text-secondary " + (wraps ? "line-clamp-\(SpotTokens.detailsCaptionLineLimit)" : "truncate")), ("parent", "lines")]))
        if !text.isEmpty { blocks.append(block("text", "words", [("title", text), ("class", "line-clamp-2"), ("parent", "lines")])) }
        return blocks
    }
}
