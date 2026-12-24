import Foundation

public struct ViewNode: Equatable, Sendable, Identifiable {
    static let parentKey = "parent"
    static let classKey = "class"
    static let multiline = "multiline"
    static let commonKeys: Set<String> = [parentKey, classKey, "title", "detail", "icon"]

    public let id: String
    public let kind: BlockKind
    public let parent: String?
    public let block: TextBlock
    private let kept: StyleCache.Kept
    public let children: [String]
    public internal(set) var part: SpotPart?
    public let value: String?
    public let countdown: Countdown?
    public let icon: Icon?
    public let source: String?
    public let values: [String: [String]]
    public let isSearch: Bool

    public var style: Style {
        kept.style
    }

    public var title: String? {
        part?.title
    }

    public var detail: String? {
        part?.detail
    }

    public var tone: MetricValue.Tone? {
        part?.tone
    }

    public var isMark: Bool {
        guard kind == .picture, let icon else { return false }
        return !icon.isPicture
    }

    private var isBareRound: Bool {
        guard case .round = part?.press else { return false }
        return style.fill == .transparent
    }

    private var lines: Int {
        kind == .hotkey ? 2 : 1
    }

    private var listRows: Int? {
        guard style.height == nil, case .list(let options, _) = part?.control else { return nil }
        return min(max(options.count, 1), SpotTokens.choiceListRows)
    }

    public var naturalSize: CGSize {
        if isBareRound { return CGSize(width: SpotTokens.slotButton, height: SpotTokens.slotButton) }
        if let listRows { return CGSize(width: SpotTokens.cell, height: SpotTokens.listRow * CGFloat(listRows) + SpotTokens.listRowGap * CGFloat(listRows - 1)) }
        return switch kind {
        case .picture where isMark: CGSize(width: SpotTokens.listIconSize, height: SpotTokens.listIconSize)
        case .picture: CGSize(width: SpotTokens.cell, height: SpotTokens.cell)
        default: CGSize(width: SpotTokens.cell, height: source == nil ? SpotTokens.listRow * CGFloat(lines) + SpotTokens.partGap * CGFloat(lines - 1) : SpotTokens.cell)
        }
    }

    init(id: String, kind: BlockKind, parent: String?, block: TextBlock, style written: Style, classes: String?, styles: StyleCache, children: [String], partKind: BlockKind?) {
        self.id = id
        self.kind = kind
        self.parent = parent
        self.block = block
        let part = partKind.flatMap { SpotPart(block: block, kind: $0, style: written) }
        self.part = part
        var style = written
        if style.grows == nil {
            let isMultiline = kind == .field && block.value(BlockKind.variantKey) == Self.multiline && style.height == nil && !style.isAbsolute
            let isFree = partKind?.source != nil && style.height == nil && !style.isSquare
            style.grows = kind == .items || isMultiline || isFree ? true : nil
        }
        kept = styles.kept(style, classes: classes, grows: style.grows)
        self.children = children
        value = block.value("value")
        countdown = kind == .text ? Countdown(block: block) : nil
        icon = kind == .picture ? Icon(text: value) : part?.icon
        source = partKind?.source
        isSearch = kind == .field && block.value(BlockKind.variantKey) == Frame.searchType
        values = source == nil ? [:] : Dictionary(grouping: block.fields, by: \.key).mapValues { $0.map(\.value) }
    }
}
