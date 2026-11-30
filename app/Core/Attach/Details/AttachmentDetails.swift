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

    public init(_ value: Subject) {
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
            room = SpotTokens.detailsHeight(lines: SpotTokens.detailsLines(of: text, besidePicture: picture != nil))
        }
        tree = Self.tree(of: blocks).tree
    }

    public init?(state chip: AttachmentChip) {
        switch chip.state {
        case .ready: return nil
        case .unread, .loading: self.init(caption: chip.appName.map { "Reading \($0)…" } ?? Self.reading, symbol: AttachmentChip.loadingSymbol)
        case .empty(let words): self.init(caption: words, symbol: Self.emptySymbol)
        case .failed(let failure): self.init(caption: failure.line, symbol: Self.failedSymbol)
        }
    }

    private init(caption: String, symbol: String) {
        label = caption
        room = SpotTokens.detailsHeight(lines: 0, captionLines: min(SpotTokens.detailsCaptionLineLimit, SpotTokens.detailsCaptionLines(of: caption)))
        blocks = Self.blocks(text: "", caption: caption, symbol: symbol, picture: nil, wraps: true)
        tree = Self.tree(of: blocks).tree
    }

    init(head value: Subject) {
        guard value.details.isEmpty else {
            self.init(value)
            return
        }
        let facts = Self.facts(of: value)
        self.init(head: facts.title, caption: facts.caption, picture: facts.picture, titleLines: value.kind == .file ? 1 : SpotTokens.menuHeadTitleLines)
    }

    init?(headState chip: AttachmentChip) {
        switch chip.state {
        case .ready: return nil
        case .unread, .loading: self.init(head: chip.appName.map { "Reading \($0)…" } ?? Self.reading, caption: nil, picture: nil, symbol: AttachmentChip.loadingSymbol)
        case .empty(let words): self.init(head: words, caption: nil, picture: nil, symbol: Self.emptySymbol)
        case .failed(let failure): self.init(head: failure.line, caption: nil, picture: nil, symbol: Self.failedSymbol)
        }
    }

    init(openHead value: Subject) {
        let facts = Self.facts(of: value)
        let title: String = switch value.payload {
        case .text(let words): String(words.prefix(Peek.textLimit))
        case .files(let files) where files.paths.count == 1: value.copy == nil ? ((files.paths[0]) as NSString).lastPathComponent : facts.title
        case .url, .files: facts.title
        }
        let lines = max(SpotTokens.menuHeadTitleLines, SpotTokens.menuHeadLines(of: title))
        self.init(head: title, caption: facts.caption, picture: facts.picture, titleLines: lines, room: SpotTokens.menuHeadRoom(lines: lines))
    }

    init?(openHeadState chip: AttachmentChip) {
        guard case .failed(let failure) = chip.state else { return nil }
        let lines = max(SpotTokens.menuHeadTitleLines, SpotTokens.menuHeadLines(of: failure.line))
        self.init(head: failure.line, caption: nil, picture: nil, symbol: Self.failedSymbol, titleLines: lines, room: SpotTokens.menuHeadRoom(lines: lines))
    }

    private init(head title: String, caption: String?, picture: String?, symbol: String? = nil, titleLines: Int = SpotTokens.menuHeadTitleLines, room: CGFloat = SpotTokens.menuHeadRoom) {
        label = title
        self.room = room
        func block(_ kind: String, _ id: String, _ fields: [(String, String)]) -> TextBlock {
            TextBlock(fields: [.init(key: kind, value: id)] + fields.map { .init(key: $0.0, value: $0.1) }, firstLine: "\(kind)=\(id)")
        }
        var blocks = [block("frame", "", [("class", "flex-row items-center gap-2")])]
        blocks.append(block("box", "lines", [("class", "flex-col grow")]))
        blocks.append(block("text", "words", [("title", title), ("class", titleLines == 1 ? "truncate" : "line-clamp-\(titleLines)"), ("parent", "lines")]))
        if let caption { blocks.append(block("text", "caption", [("title", caption), ("class", "font-detail text-secondary truncate"), ("parent", "lines")])) }
        if let picture { blocks.append(block("picture", "picture", [("icon", picture), ("class", "size-7 shrink-0 rounded-inner bg-tile overflow-hidden")])) }
        if let symbol { blocks.append(block("icon", "symbol", [("value", symbol), ("class", "text-secondary shrink-0")])) }
        self.blocks = blocks
        tree = Self.tree(of: blocks).tree
    }

    static func facts(of value: Subject) -> (title: String, caption: String, picture: String?) {
        switch value.payload {
        case .url(let url):
            let host = URL(string: url)?.host() ?? url
            return (value.title ?? url, host, nil)
        case .text(let words):
            let line = words.split(whereSeparator: \.isNewline).first.map(String.init) ?? words
            if value.type == .color { return (line, "Colour", line) }
            let count = words.split(whereSeparator: \.isWhitespace).count
            return (line, count == 1 ? "1 word" : "\(count) words", nil)
        case .files(let files):
            let paths = files.paths
            let folder = (((paths.first ?? "") as NSString).deletingLastPathComponent as NSString).lastPathComponent
            guard paths.count == 1, let path = paths.first else { return ("\(paths.count) files", folder, nil) }
            let name = value.copy == nil ? (path as NSString).lastPathComponent : value.title ?? (path as NSString).lastPathComponent
            let ending = (path as NSString).pathExtension.uppercased()
            let kind = value.type == .folder ? "Folder" : ending.isEmpty ? "File" : ending
            let caption = value.copy == nil ? "\(folder) · \(kind)" : kind
            return (middle(name, keeping: SpotTokens.menuHeadCharacters), caption, picture(of: value))
        }
    }

    static func middle(_ text: String, keeping limit: Int) -> String {
        guard text.count > limit, limit > 1 else { return text }
        let tail = (limit - 1) / 2
        return String(text.prefix(limit - 1 - tail)) + "…" + String(text.suffix(tail))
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
