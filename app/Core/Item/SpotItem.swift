import Foundation

public struct SpotItem: Equatable, Sendable {
    private final class Extras: Equatable, Sendable {
        let hides: [String]?
        let shortcut: String?
        let file: String?
        let fields: [TextBlock.Field]
        let card: SpotState?
        let openTitle: String?
        let wait: String?
        let move: FlowMove?
        let peek: [TextBlock]
        let number: NumberReading?
        let badge: String?
        let buttonIcons: [String: Icon]
        let dot: PartColor?

        init?(hides: [String]?, shortcut: String?, file: String?, fields: [TextBlock.Field], card: SpotState?, openTitle: String?, wait: String?, move: FlowMove?, peek: [TextBlock], number: NumberReading?, badge: String?, buttonIcons: [String: Icon], dot: PartColor?) {
            guard hides != nil || shortcut != nil || file != nil || !fields.isEmpty || card != nil || openTitle != nil || wait != nil || move != nil || !peek.isEmpty || number != nil || badge != nil || !buttonIcons.isEmpty || dot != nil else { return nil }
            self.hides = hides
            self.shortcut = shortcut
            self.file = file
            self.fields = fields
            self.card = card
            self.openTitle = openTitle
            self.wait = wait
            self.move = move
            self.peek = peek
            self.number = number
            self.badge = badge
            self.buttonIcons = buttonIcons
            self.dot = dot
        }

        static func == (left: Extras, right: Extras) -> Bool {
            left === right || left.hides == right.hides && left.shortcut == right.shortcut && left.file == right.file && left.fields == right.fields
                && left.card == right.card && left.openTitle == right.openTitle && left.wait == right.wait && left.move == right.move && left.peek == right.peek && left.number == right.number && left.badge == right.badge && left.buttonIcons == right.buttonIcons && left.dot == right.dot
        }
    }

    static let newRun = "openspot.new"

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
    private let extras: Extras?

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
    public let section: String?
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

    public func icon(ofButton id: String) -> Icon? {
        extras?.buttonIcons[id]
    }

    public var cardLook: AttachmentChip.Look? {
        guard let picture else { return nil }
        switch picture {
        case .image: return AttachmentChip.Look(picture)
        case .file(let path) where (path as NSString).pathExtension.lowercased() == "app": return AttachmentChip.Look(picture)
        default: return badge == nil ? nil : AttachmentChip.Look(picture)
        }
    }

    public init(title: String, subtitle: String? = nil, run: String, picture: Icon? = nil, place: String? = nil, hides: [String]? = nil, keywords: [String] = [], shortcut: String? = nil, records: Bool = false, takesShake: Bool = false, isOn: Bool = false, isToggle: Bool = false, dot: PartColor? = nil, badge: String? = nil, file: String? = nil, fields: [TextBlock.Field] = [], card: SpotState? = nil, pin: Pin? = nil, openTitle: String? = nil, wait: String? = nil, after: AfterPress = .close, move: FlowMove? = nil, section: String? = nil, number: NumberReading? = nil, showsWords: Bool = true, peek: [TextBlock] = [], buttonIcons: [String: Icon] = [:]) {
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
        extras = Extras(hides: hides, shortcut: shortcut, file: file, fields: fields, card: card, openTitle: openTitle, wait: wait, move: move, peek: peek, number: number, badge: badge, buttonIcons: buttonIcons, dot: dot)
    }

    static let dataPrefix = "data."

    var act: PeekAct? {
        PeekAct(block: TextBlock(fields: fields))
    }

    var carried: [TextBlock.Field] {
        fields.filter { $0.key.hasPrefix(Self.dataPrefix) }.map { .init(key: "openspot.item.\($0.key)", value: $0.value) }
    }

    init?(block: TextBlock, kind: BlockKind, section: String?) {
        guard let run = block.value(kind.word) else { return nil }
        let hides = block.values(ItemKey.hides)
        let records = kind == .hotkey
        let number = kind == .number || kind == .series ? NumberReading(block: block) : nil
        let style = StyleCache.shared.style(of: block.value(ViewNode.classKey) ?? "").resolved(for: [.sheet])
        self.init(
            title: block.value(ItemKey.title) ?? run,
            subtitle: block.value(ItemKey.detail),
            run: run,
            picture: Icon(text: block.value(ItemKey.icon)),
            hides: hides.isEmpty ? nil : hides,
            keywords: block.values(ItemKey.keywords).filter { !$0.isEmpty },
            shortcut: records ? block.value(ItemKey.value) ?? Trigger.unset : nil,
            records: records,
            takesShake: records && block.flag(ItemKey.shake) == true,
            isOn: !records && block.flag(kind == .toggle ? ItemKey.value : ItemKey.checked) == true,
            isToggle: kind == .toggle,
            dot: block.value(ItemKey.color).flatMap(PartColor.init(text:)),
            badge: block.value(ItemKey.badge),
            file: block.value(ItemKey.file).flatMap { $0.hasPrefix("/") ? $0 : nil },
            fields: Self.fields(of: block),
            pin: block.value(ItemKey.pin).flatMap(Pin.init(rawValue:)),
            openTitle: block.value(ItemKey.openTitle),
            wait: block.value(ItemKey.wait),
            after: AfterPress(close: block.flag(ItemKey.close)),
            move: FlowMove(item: block),
            section: section,
            number: number,
            showsWords: !style.hidesWords,
            peek: kind == .item && block.children.first.map(BlockKind.peek.holds) == true ? block.children : [],
            buttonIcons: Self.buttonIcons(of: block)
        )
    }

    private static let buttonIcon = ItemKey.icon.rawValue + "."

    private static func buttonIcons(of block: TextBlock) -> [String: Icon] {
        var icons: [String: Icon] = [:]
        for field in block.fields where field.key.hasPrefix(buttonIcon) {
            icons[String(field.key.dropFirst(buttonIcon.count))] = Icon(text: field.value)
        }
        return icons
    }

    private static func fields(of block: TextBlock) -> [TextBlock.Field] {
        block.fields.dropFirst().filter { $0.key.hasPrefix(dataPrefix) || $0.key == PeekAct.key || Thing.rowKeys.contains($0.key) }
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

    public var icon: FileIcon? {
        picture?.fileIcon
    }
}
