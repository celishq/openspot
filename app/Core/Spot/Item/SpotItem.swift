import Foundation

public struct SpotItem: Equatable, Sendable {
    private struct Extras: Equatable, Sendable {
        static let none = Extras()

        var hides: [String]?
        var shortcut: String?
        var file: String?
        var fields: [TextBlock.Field] = []
        var card: SpotState?
        var openTitle: String?
        var wait: String?
        var move: FlowMove?
        var peek: [TextBlock] = []
        var number: NumberReading?
        var badge: String?
        var dot: PartColor?
        var switchID: String?
        var placeholder: String?
        var typed: String?
    }

    static let newRun = "openspot.new"
    static let textInput = "openspot.text"

    public let title: String
    public let subtitle: String?
    public let run: String
    public let picture: Icon?
    public let place: String?
    public let keywords: [String]
    public let records: Bool
    public let takesShake: Bool
    public let isOn: Bool
    public let isToggle: Bool
    public let pin: Pin?
    public let isSelectable: Bool
    public let startsSelected: Bool
    public let isHeading: Bool
    private var extras: OneCopy<Extras>?

    public enum Pin: String, Sendable {
        case top, bottom
    }

    public var isNewRow: Bool {
        run == Self.newRun
    }

    public var isPinned: Bool {
        pin != nil
    }
    public let after: AfterPress
    public private(set) var section: String?
    public let showsWords: Bool

    public var hides: [String]? { extras?.hides }
    public var shortcut: String? { extras?.shortcut }
    public var file: String? { extras?.file }
    public var fields: [TextBlock.Field] { extras?.fields ?? [] }
    public var card: SpotState? { extras?.card }
    public var openTitle: String? { extras?.openTitle }
    public var wait: String? { extras?.wait }
    public var move: FlowMove? { extras?.move }
    public var peek: [TextBlock] { extras?.peek ?? [] }
    public var number: NumberReading? { extras?.number }
    public var badge: String? { extras?.badge }
    public var dot: PartColor? { extras?.dot }
    public var switchID: String? { extras?.switchID }
    public var placeholder: String? { extras?.placeholder }
    public var typed: String? { extras?.typed }

    var takesText: Bool {
        guard placeholder != nil else { return false }
        return act == nil || act?.word != nil
    }

    func typing(_ text: String) -> SpotItem {
        var item = self
        item.extras = extras?.with(\.typed, text)
        return item
    }

    public var cardIcon: Icon? {
        guard let picture else { return nil }
        switch picture {
        case .image, .logo: return picture
        case .file(let path) where (path as NSString).pathExtension.lowercased() == "app": return picture
        default: return badge == nil ? nil : picture
        }
    }

    public init(title: String, subtitle: String? = nil, run: String, picture: Icon? = nil, place: String? = nil, hides: [String]? = nil, keywords: [String] = [], shortcut: String? = nil, records: Bool = false, takesShake: Bool = false, isOn: Bool = false, isToggle: Bool = false, dot: PartColor? = nil, badge: String? = nil, file: String? = nil, fields: [TextBlock.Field] = [], card: SpotState? = nil, pin: Pin? = nil, openTitle: String? = nil, wait: String? = nil, after: AfterPress = .close, move: FlowMove? = nil, section: String? = nil, number: NumberReading? = nil, showsWords: Bool = true, peek: [TextBlock] = [], isSelectable: Bool = true, startsSelected: Bool = false, isHeading: Bool = false, switchID: String? = nil, placeholder: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.run = run
        self.picture = picture
        self.place = place
        self.keywords = keywords
        self.records = records
        self.takesShake = takesShake
        self.isOn = isOn
        self.isToggle = isToggle
        self.pin = pin
        self.after = after
        self.section = section
        self.showsWords = showsWords
        self.isSelectable = isSelectable
        self.startsSelected = startsSelected
        self.isHeading = isHeading
        let extras = Extras(hides: hides, shortcut: shortcut, file: file, fields: fields, card: card, openTitle: openTitle, wait: wait, move: move, peek: peek, number: number, badge: badge, dot: dot, switchID: switchID, placeholder: placeholder)
        self.extras = extras == .none ? nil : OneCopy(extras)
    }

    func sharesExtras(with other: SpotItem) -> Bool {
        extras != nil && extras === other.extras
    }

    func placed(in section: String?) -> SpotItem {
        var item = self
        item.section = section
        return item
    }

    func sharing(_ other: SpotItem?) -> SpotItem {
        guard let other, extras == other.extras else { return self }
        var item = self
        item.extras = other.extras
        return item
    }

    var act: BlockAct? {
        BlockAct(block: TextBlock(fields: fields))
    }

    var carried: [TextBlock.Field] {
        TextBlock(fields: fields).carried + (typed.map { [TextBlock.Field(key: Self.textInput, value: $0)] } ?? [])
    }

    init?(block: TextBlock, kind: BlockKind, section: String?) {
        guard let run = block.value(kind.word) else { return nil }
        let act = BlockAct(block: block)
        let hides = block.values(ItemKey.hides)
        let records = kind == .hotkey
        let control = kind == .item ? block.children.first { Self.isControl($0) && $0.value(ViewNode.parentKey) == run } : nil
        let toggle = control.flatMap { BlockKind.toggle.holds($0) ? $0 : nil }
        let number = kind == .number || kind == .series ? NumberReading(block: block) : control.flatMap { toggle == nil ? NumberReading(block: $0) : nil }
        let style = StyleCache.shared.style(of: block.value(ViewNode.classKey) ?? "").resolved(for: [.sheet])
        let held = block.children.filter { !Self.isPress($0) && $0 != control }
        self.init(
            title: block.value(ItemKey.title) ?? (kind == .text ? block.value(ItemKey.value) : nil) ?? run,
            subtitle: block.value(ItemKey.detail),
            run: run,
            picture: Icon(text: block.value(ItemKey.icon)),
            hides: hides.isEmpty ? nil : hides,
            keywords: block.values(ItemKey.keywords).filter { !$0.isEmpty },
            shortcut: records ? block.value(ItemKey.value) ?? Trigger.unset : nil,
            records: records,
            takesShake: records && block.flag(ItemKey.shake) == true,
            isOn: !records && (toggle?.flag(ItemKey.value) ?? block.flag(kind == .toggle ? ItemKey.value : ItemKey.checked)) == true,
            isToggle: kind == .toggle || toggle != nil,
            dot: block.value(ItemKey.color).flatMap(PartColor.init(text:)),
            badge: block.value(ItemKey.badge),
            file: block.value(ItemKey.file).flatMap { $0.hasPrefix("/") ? $0 : nil },
            fields: Self.fields(of: block),
            pin: block.value(ItemKey.pin).flatMap(Pin.init(rawValue:)),
            openTitle: block.children.first(where: Self.isPress)?.value(ItemKey.title),
            wait: block.value(ItemKey.wait),
            after: AfterPress(close: block.flag(ItemKey.close), act: act, else: block.value(ItemKey.close) == AfterPress.done.rawValue ? .done : kind.word == BlockKind.field.word ? .stay : .close),
            move: FlowMove(act),
            section: section,
            number: number,
            showsWords: !style.hidesWords,
            peek: held.first.map(BlockKind.peek.holds) == true ? held : [],
            isSelectable: BlockKind.isSelectable(block),
            startsSelected: block.flag(BlockKind.selectedKey) == true,
            isHeading: block.value(BlockKind.variantKey) == BlockKind.heading,
            switchID: toggle?.value(BlockKind.toggle.word),
            placeholder: block.value(ItemKey.placeholder)
        )
    }

    static func isControl(_ block: TextBlock) -> Bool {
        [BlockKind.toggle, .number, .series].contains { $0.holds(block) }
    }

    static func isPress(_ block: TextBlock) -> Bool {
        BlockKind.button.holds(block) && block.fields.first?.value == ScriptEntry.press.name
    }

    private static func fields(of block: TextBlock) -> [TextBlock.Field] {
        block.fields.dropFirst().filter { $0.key.hasPrefix(TextBlock.dataPrefix) || $0.key == BlockAct.key || Thing.rowKeys.contains($0.key) }
    }

    public var symbol: String? {
        picture?.symbol
    }

    public var iconFile: String? {
        picture?.file
    }

    public var image: String? {
        picture?.image
    }

    public var glyph: String? {
        picture?.glyph
    }

    public var color: String? {
        picture?.color
    }

    public func path(in spot: Spot) -> String {
        [spot.name, place].compactMap { $0 }.joined(separator: " › ")
    }
}
