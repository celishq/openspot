import Foundation

public struct SpotPart: Equatable, Sendable, Identifiable {
    public struct Option: Equatable, Sendable {
        public let id: String
        public let title: String
        public let icon: Icon?
        public let color: PartColor?

        public init(id: String, title: String, icon: String? = nil, color: String? = nil) {
            self.id = id
            self.title = title
            self.icon = Icon(text: icon)
            self.color = color.flatMap(PartColor.init(text:))
        }
    }

    public enum Control: Equatable, Sendable {
        case none
        case toggle(Bool)
        case slider(level: Double, min: Double, max: Double)
        case swatches([Option], value: String?)
        case menu([Option], value: String?)
        case text(String, placeholder: String?, isReadOnly: Bool)
        case list([Option], value: String?)
        case number(NumberReading)
        case image(String)
        case shortcut(String)
    }

    public var title: String? {
        if case .round = press { return nil }
        return words
    }

    public var label: String {
        words ?? id.capitalized
    }

    public enum Press: Equatable, Sendable {
        case none
        case line
        case round(Icon)
    }

    public enum Look: Equatable, Sendable {
        case tile, chip, strong, bare
        case tone(MetricValue.Tone)

        public init?(style: Style) {
            switch style.fill {
            case .accent: self = .strong
            case .good: self = .tone(.good)
            case .warn: self = .tone(.warn)
            case .bad: self = .tone(.bad)
            case .tile: self = .tile
            case .transparent: self = .bare
            default:
                guard style.corner == .full else { return nil }
                self = .chip
            }
        }

        public static func fillsCardRoom(_ look: Look?, grows: Bool) -> Bool {
            switch look {
            case .strong, .tone: true
            case nil: grows
            default: false
            }
        }
    }

    public let id: String
    public let kind: String
    private var words: String?
    public let detail: String?
    public internal(set) var icon: Icon?
    public let tone: MetricValue.Tone?
    public let color: PartColor?
    public private(set) var control: Control
    public let press: Press
    public let key: ActionKey?
    public let asksToRecord: Bool
    public let after: AfterPress
    public let wait: String?
    public let isTick: Bool
    public let isMultiline: Bool
    public let caretLine: Int?
    public let filePath: String?
    public let isSelectable: Bool
    let act: BlockAct?
    let carried: [TextBlock.Field]

    public struct NumberPiece: Equatable, Sendable {
        public let text: String
        public let isUnit: Bool
    }

    public init?(block: TextBlock, kinds: [BlockKind] = BlockKind.all) {
        guard let kind = BlockKind.of(block, in: kinds) else { return nil }
        self.init(block: block, kind: kind, style: StyleCache.shared.style(of: block.value(ViewNode.classKey) ?? ""))
    }

    init?(block: TextBlock, kind: BlockKind, style: Style) {
        guard let id = block.value(kind.word) else { return nil }
        self.id = id
        self.kind = kind.name
        detail = block.value("detail")
        key = kind == .hotkey ? nil : block.value("shortcut").flatMap(ActionKey.init(text:))
        asksToRecord = kind == .hotkey && block.flag("recording") == true
        isSelectable = BlockKind.isSelectable(block)
        act = BlockAct(block: block)
        after = AfterPress(close: block.flag("close"), act: act, else: kind.presses || isSelectable && kind.word != BlockKind.field.word ? .close : .stay)
        wait = block.value("wait")
        let style = style.resolved(for: [.sheet])
        isTick = kind.takesTick && block.value(BlockKind.variantKey) == "tick"
        isMultiline = kind == .field && block.value(BlockKind.variantKey) == ViewNode.multiline
        caretLine = isMultiline ? block.value(BlockKind.caretKey).flatMap { Int($0) } : nil
        filePath = isMultiline && BlockKind.editsFile(block) ? block.value("value") : nil
        carried = kind.presses ? block.carried : []
        let icon = Icon(text: block.value("icon"))
        let color = block.value("color").flatMap(PartColor.init(text:))
        tone = MetricValue.Tone(color: color)
        self.color = kind.takesColor ? color : nil
        let words = kind.word == BlockKind.text.word ? block.value("value") : block.value("title")
        self.words = words
        let round = kind.presses && (words == nil || style.hidesWords) && style.corner == .full ? icon : nil
        self.icon = round == nil ? icon : nil
        press = kind.presses ? round.map(Press.round) ?? .line : .none
        control = kind.control(block)
    }

    public static func end(ofLine line: Int, in text: NSString) -> Int {
        var end = 0
        for number in 1...max(line, 1) {
            let start = number == 1 ? 0 : end + 1
            guard start <= text.length else { return text.length }
            let next = text.range(of: "\n", options: .literal, range: NSRange(location: start, length: text.length - start))
            guard next.location != NSNotFound else { return text.length }
            end = next.location
        }
        return end
    }

    public var numberPieces: [NumberPiece] {
        guard let reading = number else { return [] }
        let number = reading.text
        let unit = reading.unit
        guard let unit, let range = number.range(of: unit, options: .backwards) else { return [NumberPiece(text: number, isUnit: false)] }
        return [
            NumberPiece(text: String(number[..<range.lowerBound]), isUnit: false),
            NumberPiece(text: unit, isUnit: true),
            NumberPiece(text: String(number[range.upperBound...]), isUnit: false),
        ].filter { !$0.text.isEmpty }
    }

    public var number: NumberReading? {
        guard case .number(let reading) = control else { return nil }
        return reading
    }

    static func options(of block: TextBlock) -> [Option] {
        block.children.compactMap { child in
            child.value("option").map { Option(id: child.value("value") ?? $0, title: child.value("title") ?? $0, icon: child.value("icon"), color: child.value("color")) }
        }
    }

    public var value: String? {
        switch control {
        case .none, .number, .image: nil
        case .toggle(let on): on ? "true" : "false"
        case .slider(let level, _, _): String(Int(level.rounded()))
        case .swatches(_, let value), .menu(_, let value), .list(_, let value): value
        case .text(let text, _, _): text
        case .shortcut(let text): text
        }
    }

    public var closesOnSet: Bool {
        switch control {
        case .text, .slider: false
        default: after == .close
        }
    }

    public var fillsHeight: Bool {
        switch control {
        case .text: isMultiline
        case .list, .number, .image: true
        default: false
        }
    }

    public func fillsWidth(as look: Look?) -> Bool {
        if look == .chip || look == .bare { return title != nil && control != .none }
        if case .round = press { return false }
        return true
    }

    public var isPressable: Bool {
        press != .none
    }

    public var showsWords: Bool {
        if case .round = press { return detail != nil }
        return true
    }

    public var isEditable: Bool {
        if case .text(_, _, false) = control { return true }
        return false
    }

    public var isFocusable: Bool {
        switch control {
        case .toggle, .shortcut, .menu, .slider: true
        case .text(_, _, let isReadOnly): !isReadOnly
        default: press != .none || isSelectable
        }
    }

    public func isTiledNumber(as look: Look?) -> Bool {
        number != nil && isFocusable && look != .bare
    }

    public mutating func set(_ value: String) {
        switch control {
        case .none, .number, .image: break
        case .list(let items, _): control = .list(items, value: value)
        case .toggle: control = .toggle(value == "true")
        case .slider(_, let low, let high): control = .slider(level: Double(value) ?? low, min: low, max: high)
        case .swatches(let options, _): control = .swatches(options, value: value)
        case .menu(let options, _): control = .menu(options, value: value)
        case .shortcut: control = .shortcut(value)
        case .text(_, let placeholder, let isReadOnly):
            control = .text(value, placeholder: placeholder, isReadOnly: isReadOnly)
        }
    }
}
