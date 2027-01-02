import Foundation

public struct BlockKind: Sendable, Equatable {
    public let name: String
    public let word: String
    let picks: @Sendable (TextBlock) -> Bool
    let keys: Set<String>
    let isOpen: Bool
    let holdsValue: Bool
    let isReading: Bool
    let takesColor: Bool
    let presses: Bool
    let takesTick: Bool
    let control: @Sendable (TextBlock) -> SpotPart.Control
    let faults: @Sendable (TextBlock) -> [String]
    let field: (@Sendable (TextBlock, String, String) -> ItemForm.Field)?
    let source: String?

    init(
        name: String,
        word: String? = nil,
        picks: @escaping @Sendable (TextBlock) -> Bool = { _ in true },
        keys: Set<String> = [],
        isOpen: Bool = false,
        holdsValue: Bool = false,
        isReading: Bool = false,
        takesColor: Bool = false,
        presses: Bool = false,
        takesTick: Bool = false,
        control: @escaping @Sendable (TextBlock) -> SpotPart.Control = { _ in .none },
        faults: @escaping @Sendable (TextBlock) -> [String] = BlockKind.keyFaults,
        field: (@Sendable (TextBlock, String, String) -> ItemForm.Field)? = nil,
        source: String? = nil
    ) {
        self.name = name
        self.word = word ?? name
        self.picks = picks
        self.keys = keys
        self.isOpen = isOpen
        self.holdsValue = holdsValue
        self.isReading = isReading
        self.takesColor = takesColor
        self.presses = presses
        self.takesTick = takesTick
        self.control = control
        self.faults = faults
        self.field = field
        self.source = source
    }

    init(view word: String, source: String) {
        self.init(name: word, isOpen: true, faults: { _ in [] }, source: source)
    }

    public static func kinds(views: [String: String]) -> [BlockKind] {
        views.isEmpty ? all : all + views.sorted { $0.key < $1.key }.map { BlockKind(view: $0.key, source: $0.value) }
    }

    public static func == (first: BlockKind, second: BlockKind) -> Bool {
        first.name == second.name
    }

    public static let all = [text, item, series, number, picture, toggle, slider, hotkey, choice, field, button]

    static let lists = [items, peek, guide, option, box]

    static let wordsKinds = [text, item]

    public static let controls = [button, field, slider, hotkey, toggle, choice, number, series]

    public static var words: Set<String> {
        Set((all + lists).map(\.word))
    }

    static let recentsKey = "recents"
    static let hotkeysKey = "hotkeys"
    static let opensPeekKey = "peek"
    static let reorderKey = "reorder"
    static let newKey = "new"
    static let selectedKey = "selected"
    static let variantKey = "variant"
    static let typeKey = "type"
    static let markdown = "markdown"

    static func of(_ block: TextBlock, in kinds: [BlockKind]) -> BlockKind? {
        guard let word = block.fields.first?.key else { return nil }
        return kinds.first { $0.word == word && $0.picks(block) } ?? (word.contains(".") ? dotted(word) : nil)
    }

    static func dotted(_ word: String) -> BlockKind {
        BlockKind(name: text.name, word: word, isOpen: true, holdsValue: true, isReading: true, faults: { _ in [] })
    }

    static func holder(of block: TextBlock) -> BlockKind? {
        lists.first { $0.holds(block) }
    }

    func holds(_ block: TextBlock) -> Bool {
        block.fields.first?.key == word && picks(block)
    }

    func formField(of block: TextBlock) -> ItemForm.Field? {
        guard let field, let name = block.value(word), let label = block.value("title") else { return nil }
        return field(block, name, label)
    }

    public static let text = BlockKind(
        name: "text",
        keys: ["value", "color", variantKey, Countdown.untilKey, selectableKey],
        holdsValue: true,
        isReading: true,
        takesColor: true,
        faults: { block in
            let faults = BlockKind.keyFaults(in: block) + Countdown.faults(in: block)
            guard let look = block.value(variantKey) else { return faults }
            let id = block.value("text") ?? ""
            guard look == markdown else { return faults + ["the text \(id) has an unknown variant: \(look). Use markdown"] }
            return block.value(Countdown.untilKey) == nil ? faults : faults + ["the text \(id) has variant=\(look) and until. A countdown takes no variant"]
        }
    )

    public static let item = BlockKind(
        name: "item",
        keys: itemKeys,
        holdsValue: true,
        isReading: true,
        takesColor: true,
        faults: { block in
            guard let look = block.value(variantKey), look != heading else { return [] }
            return ["the item \(block.value("item") ?? "") has an unknown variant: \(look). Use \(heading)"]
        }
    )

    public static let number = BlockKind(
        name: "number",
        picks: { NumberLook(block: $0) != .series },
        keys: numberKeys,
        holdsValue: true,
        isReading: true,
        takesColor: true,
        control: { .number(NumberReading(block: $0)) },
        faults: { block in
            let id = block.value("number") ?? ""
            var faults = BlockKind.keyFaults(in: block) + Countdown.faults(in: block)
            if let look = block.value(variantKey) {
                if block.value(Countdown.untilKey) != nil { faults.append("the number \(id) has variant=\(look) and until. A countdown takes no variant") }
                if NumberLook(variant: look) == nil {
                    faults.append("the number \(id) has an unknown variant: \(look). Use ring, bar, list or series")
                } else if block.number("max") == nil, look != "list", block.values("value").count < 2, block.children.count < 2 {
                    faults.append("the number \(id) has variant=\(look), which needs a max")
                }
            }
            return faults
        }
    )

    public static let series = BlockKind(
        name: "series",
        word: "number",
        picks: { NumberLook(block: $0) == .series },
        keys: numberKeys,
        holdsValue: true,
        isReading: true,
        control: { .number(NumberReading(block: $0)) }
    )

    public static let picture = BlockKind(name: "picture", keys: ["value", selectableKey], control: { Icon(text: $0.value("value"))?.image.map(SpotPart.Control.image) ?? .none })

    public static let toggle = BlockKind(
        name: "switch",
        word: "field",
        picks: { $0.value(typeKey) == "bool" },
        keys: fieldKeys,
        holdsValue: true,
        takesTick: true,
        control: { .toggle($0.flag("value") ?? false) },
        field: { block, name, label in ItemForm.Field(name: name, label: label, type: .switch, value: block.flag("value") == true ? "true" : "false") }
    )

    public static let slider = BlockKind(
        name: "slider",
        word: "field",
        picks: { $0.value(variantKey) == "slider" },
        keys: fieldKeys,
        holdsValue: true,
        control: { block in
            let range = range(of: block)
            return .slider(level: block.number("value") ?? 0, min: range.low, max: range.high)
        },
        faults: { block in
            let range = range(of: block)
            guard let level = block.number("value"), level < range.low || level > range.high else { return BlockKind.keyFaults(in: block) }
            let fault = "the part \(block.fields.first?.value ?? "") has a level of \(Int(level)), outside \(Int(range.low)) to \(Int(range.high))"
            return [fault] + BlockKind.keyFaults(in: block)
        },
        field: { block, name, label in
            let low = range(of: block).low
            let range = low...max(range(of: block).high, low + 1)
            let level = min(max(block.number("value") ?? low, range.lowerBound), range.upperBound)
            return ItemForm.Field(name: name, label: label, type: .slider, value: String(Int(level.rounded())), range: range)
        }
    )

    public static let hotkey = BlockKind(
        name: "hotkey",
        word: "field",
        picks: { $0.value(typeKey) == "shortcut" },
        keys: fieldKeys.union([shakeKey]),
        control: { .shortcut($0.value("value") ?? "") },
        faults: { block in
            guard let shortcut = block.value("value"), Shortcut(text: shortcut) == nil else { return [] }
            return ["the part \(block.fields.first?.value ?? "") needs a shortcut that holds cmd, ctrl or option: \(shortcut)"]
        }
    )

    public static let field = BlockKind(
        name: "field",
        keys: fieldKeys,
        control: text(of:),
        faults: { block in
            var faults = BlockKind.keyFaults(in: block)
            if case .textFile(let path, _, _) = text(of: block), !path.hasPrefix("/") {
                faults.append("the field \(block.value("field") ?? "") edits a file, so its value is the file's whole path, from /")
            }
            guard let line = block.value(caretKey), Int(line).map({ $0 > 0 }) != true || block.value(variantKey) != ViewNode.multiline else { return faults }
            return faults + ["the field \(block.value("field") ?? "") has caret=\(line). Use the number of a line, from 1, on a field with variant=multiline"]
        },
        field: { block, name, label in
            let isMultiline = block.value(variantKey) == ItemForm.Field.Kind.multiline.rawValue
            let takes = isMultiline ? nil : block.value(typeKey).flatMap(ValueType.init(name:)).flatMap { $0.kind == .file ? $0 : nil }
            let type: ItemForm.Field.Kind = isMultiline ? .multiline : takes == nil ? .text : .file
            return ItemForm.Field(name: name, label: label, type: type, value: block.value("value"), required: block.flag("required"), placeholder: block.value("placeholder"), isReadOnly: block.flag("readonly") ?? false, pick: takes.map { FilePick(takes: [], isMany: $0.isList) })
        }
    )

    public static let choice = BlockKind(
        name: "choice",
        word: "field",
        picks: { ["choice", "[choice]"].contains($0.value(typeKey)) },
        keys: fieldKeys,
        control: { block in
            switch block.value(variantKey) {
            case "swatches": .swatches(SpotPart.options(of: block), value: block.value("value"))
            case "list": .list(SpotPart.options(of: block), value: block.value("value"))
            default: .menu(SpotPart.options(of: block), value: block.value("value"))
            }
        },
        field: { block, name, label in
            let options = SpotPart.options(of: block)
            guard block.value(typeKey) == "[choice]" else {
                return ItemForm.Field(name: name, label: label, type: .choice, value: block.value("value") ?? options.first?.id, options: options)
            }
            return ItemForm.Field(name: name, label: label, type: .choice, value: options.first?.id, options: options, picks: Set(block.values("value")))
        }
    )

    public static let button = BlockKind(name: "button", keys: ["title", "icon", BlockAct.key, "wait", "close", "shortcut", "scope", "confirm", "placeholder", pinKey, Manifest.Action.destructiveKey], presses: true)

    public static let items = BlockKind(name: "items", word: "box", picks: { BoxRole(of: $0) == .list }, keys: boxKeys.union([ListColumns.numbersKey, ListColumns.sortKey, pinKey, RowSelection.key]), faults: { ListColumns.faults(in: $0) + RowSelection.faults(in: $0) })

    public static let option = BlockKind(name: "option", keys: ["title", "value", "icon", "color"])

    public static let box = BlockKind(name: "box", keys: boxKeys, faults: BoxRole.faults)

    public static let peek = BlockKind(name: "peek", word: "box", picks: { BoxRole(of: $0) == .peek }, keys: boxKeys)

    static let guide = BlockKind(name: "guide", word: "box", picks: { BoxRole(of: $0) == .guide }, keys: boxKeys.union(["title", "detail"]))

    private static func range(of block: TextBlock) -> (low: Double, high: Double) {
        (block.number("min") ?? 0, block.number("max") ?? 100)
    }
}
