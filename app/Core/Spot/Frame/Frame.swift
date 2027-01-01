import Foundation

public struct Frame: Equatable, Sendable {
    public struct Field: Equatable, Sendable {
        public let block: TextBlock
        let kind: BlockKind
    }

    public static let empty = Frame(grouped: [], kinds: [])

    public private(set) var root: TextBlock?
    private(set) var closingActions: Set<String> = []
    public private(set) var items: [SpotItem] = []
    public private(set) var picks: [String: SpotItem] = [:]
    public private(set) var fields: [Field] = []
    public private(set) var actions: [CommandAction] = []
    public private(set) var openTitle: String?
    public private(set) var pick = AfterPress.close
    public private(set) var rows: [[String]] = []
    public private(set) var control: SpotPart?
    public private(set) var valuePart: SpotPart?
    private(set) var searchField: TextBlock?
    public private(set) var errors: [String] = []
    public private(set) var unknownKeys: [String] = []
    public private(set) var value: TextBlock?
    private(set) var valueKind: BlockKind?
    private var barValue: TextBlock?
    private var barKind: BlockKind?
    public private(set) var hasBar = false
    public private(set) var face = ViewTree.empty
    public private(set) var tree = ViewTree.empty
    private var partIDs: [String] = []
    public private(set) var columns = 1
    public private(set) var hotkeys = false
    public private(set) var opensPeek = false
    public private(set) var recents = true
    public private(set) var reorderAction: String?
    public private(set) var listColumns: ListColumns?
    public private(set) var picksMany = false
    public private(set) var newActionID: String?
    public private(set) var ends: [String] = []
    public private(set) var start: String?
    public private(set) var select: String?
    public private(set) var shape = CardShape()
    public private(set) var sheets: [CarriedSheet] = []
    public let isPicture: Bool
    public let isMark: Bool
    let failure: SpotError?
    let isBlank: Bool

    private static let sheetRoot = RootKey.block([.init(key: ViewNode.classKey, value: "gap-inner")])
    private static let itemsBlock = BoxRole.list.box("items")
    static let searchType = "search"
    static let sheetPlaces: [Set<Style.Variant>] = [[.sheet, .dark], [.sheet, .light], [.sheet, .menubarSheet, .dark], [.sheet, .menubarSheet, .light]]

    private static func known(_ block: TextBlock, kinds: [BlockKind], unknown: inout [String]) -> TextBlock {
        let word = block.fields.first?.key ?? ""
        let keys = BlockKind.unknownKeys(of: block, kinds: kinds, isApp: true)
        for key in keys where !unknown.contains("\(key) on a \(word)") { unknown.append("\(key) on a \(word)") }
        let children = block.children.map { known($0, kinds: kinds, unknown: &unknown) }
        return block.dropping(keys, children: children)
    }

    static func grouping(_ blocks: [TextBlock]) -> [TextBlock] {
        var grouped: [TextBlock] = []
        var holders: [String: Int] = [:]
        var peeks: [String: Int] = [:]
        for block in blocks {
            let id = block.fields.first.flatMap { $0.value.isEmpty ? nil : $0.value }
            let parent = block.value(ViewNode.parentKey)
            let holder = parent.flatMap { holders[$0] }.map { (index: $0, block: grouped[$0]) }
            if let holder, takes(block, in: holder.block) {
                grouped[holder.index] = holder.block.adding(child: block)
                if BlockKind.peek.holds(block), let id { peeks[id] = holder.index }
            } else if let index = parent.flatMap({ peeks[$0] }) {
                grouped[index] = grouped[index].adding(child: block)
                if let id { peeks[id] = index }
            } else {
                if let id, !BlockKind.peek.holds(block) { holders[id] = grouped.count }
                grouped.append(block)
            }
        }
        return grouped
    }

    private static func takes(_ child: TextBlock, in holder: TextBlock) -> Bool {
        if SpotItem.isPress(child) { return BlockKind.item.holds(holder) || BlockKind.number.holds(holder) }
        if BlockKind.option.holds(child) { return BlockKind.choice.holds(holder) }
        if BlockKind.item.holds(holder), SpotItem.isControl(child) { return true }
        if BlockKind.peek.holds(child) { return !BlockKind.box.holds(holder) }
        return BlockKind.number.holds(child) && BlockKind.number.holds(holder)
    }

    static func placed(in tree: ViewTree) -> Set<String> {
        tree.isWritten ? Set(tree.nodes.keys).subtracting(tree.listed) : []
    }

    public init(text: String, kinds: [BlockKind] = BlockKind.all, pictures: SiteReach = .nowhere, declared: [Manifest.Action] = []) {
        FrameParses.meter?.add()
        let read = pictures.admitted(TextBlock.blocks(in: text))
        let blocks = declared.isEmpty ? read : read.map { $0.taking(from: declared) }
        self.init(grouped: Self.grouping(blocks), kinds: kinds)
        sheets = CarriedSheet.texts(in: blocks).compactMap { CarriedSheet(text: $0, kinds: kinds, pictures: pictures, declared: declared) }
    }

    init(text: String, of spot: Spot) {
        self.init(text: text, kinds: spot.kinds, pictures: spot.pictureSites, declared: spot.actions)
    }

    @concurrent static func reading(_ text: String, of spot: Spot?) async -> Frame {
        spot.map { Frame(text: text, of: $0) } ?? Frame(text: text)
    }

    init(grouped written: [TextBlock], kinds: [BlockKind]) {
        var unknown: [String] = []
        let blocks = GuideBox.laidOut(TextBlock.patching([], with: written) { ViewTree.patchID(of: $0, in: kinds) }.map { CarriedSheet.dropped(from: Self.known($0, kinds: kinds, unknown: &unknown)) })
        unknownKeys = unknown
        MarkdownCache.shared.readAhead(blocks)
        let frame = FrameRoot(blocks: blocks, kinds: kinds)
        isPicture = frame.isPicture
        isMark = frame.isMark
        failure = frame.failure
        let head = frame.block
        let isBare = head?.fields.first?.key == RootKey.frame.rawValue && head?.fields.allSatisfy { CardShape.keys.contains($0.key) } == true
        let content = blocks.indices.filter { $0 != frame.index && !RootKey.isMark(blocks[$0]) }.map { blocks[$0] }
        isBlank = isBare && content.isEmpty
        shape = CardShape(rows: CardShape.rows(in: head), isEmpty: isBare && content.allSatisfy(CardShape.isOffCard))
        tree = ViewTree(blocks: blocks, root: head, kinds: kinds)
        let list = blocks.first(where: BlockKind.items.holds)
        let repeated = list?.fields.first?.value
        hotkeys = list?.flag(BlockKind.hotkeysKey) == true
        opensPeek = list?.flag(BlockKind.opensPeekKey) == true
        recents = list?.flag(BlockKind.recentsKey) != false
        reorderAction = list?.value(BlockKind.reorderKey)
        listColumns = list.flatMap { tree.node($0.fields[0].value)?.parent == nil ? ListColumns(list: $0) : nil }
        newActionID = list?.value(BlockKind.newKey)
        if let repeated, let style = tree.node(repeated)?.style.resolved(for: [.sheet]), style.arrangement == .grid {
            columns = style.columns ?? 1
        }
        let isGrid = repeated.flatMap(tree.node)?.style.resolved(for: [.sheet]).arrangement == .grid
        picksMany = !isGrid && list?.value(RowSelection.key) == RowSelection.many
        let placed = Self.placed(in: tree)
        var runs = Set<String>()
        var listedRows: [TextBlock] = []
        var values: [(block: TextBlock, kind: BlockKind)] = []
        var unplaced: [TextBlock] = []
        items.reserveCapacity(blocks.count)
        for (index, block) in blocks.enumerated() {
            let word = block.fields.first?.key
            if word == BlockKind.box.word {
                if BlockKind.peek.holds(block) { errors.append(block.firstLine) }
                continue
            }
            if let kind = BlockKind.of(block, in: kinds) {
                let id = block.value(kind.word)
                let isPlaced = id.map(placed.contains) ?? false
                if kind.presses, let id, !isPlaced {
                    take(action: id, block)
                } else if Self.isSearch(block) {
                    searchField = block
                } else if id != nil {
                    if kind.field != nil { fields.append(Field(block: block, kind: kind)) }
                    if kind.holdsValue { values.append((block, kind)) }
                    if isPlaced, let id, BlockKind.isSelectable(block) { picks[id] = SpotItem(block: block, kind: kind, section: nil) }
                    if !isPlaced, kind == .choice {
                        unplaced.append(block)
                    } else if !isPlaced, !(id.map(tree.headingIDs.contains) ?? false), let item = SpotItem(block: block, kind: kind, section: id.flatMap { tree.group(of: $0) }) {
                        listedRows.append(block)
                        if runs.insert(item.run).inserted { items.append(item.sharing(items.last)) }
                    }
                } else {
                    errors.append(block.firstLine)
                }
            } else if index == frame.index {
                root = block
                take(marks: block)
            } else if RootKey.isMark(block) {
                take(marks: block)
            } else {
                errors.append(block.firstLine)
            }
        }
        partIDs = tree.partIDs(shownIn: Self.sheetPlaces) + tree.rowButtonIDs
        if partIDs.contains(where: { tree.node($0)?.source != nil }) {
            rows = listedRows.map { $0.fields.flatMap { [$0.key, $0.value] } }
        }
        face = tree.isWritten || !tree.places.isEmpty ? tree : .empty
        let cardSizes = SpotSize.all.filter(tree.draws(on:))
        let onCard = cardSizes.isEmpty ? nil : Set(cardSizes.flatMap { tree.shown(in: Style.Variant.card($0)) })
        if let onCard {
            let carded = onCard.compactMap { tree.node($0)?.part }
            control = carded.count == 1 ? carded.first.flatMap(Self.cardControl) : nil
        }
        let placedValues = values.filter { (onCard ?? placed).contains($0.block.fields.first?.value ?? "") }
        let sole = placedValues.isEmpty ? values : placedValues
        let held = onCard != nil && !placedValues.isEmpty ? placedValues.first : sole.count == 1 ? sole.first : nil
        value = held?.block
        valueKind = held?.kind
        valuePart = held?.block.fields.first.flatMap { tree.node($0.value)?.part }
        let barred = tree.drawsOnBar ? tree.shown(in: [.menubar]) : []
        let shown = barred.lazy.compactMap { id in values.first { $0.block.fields.first?.value == id } }.first
        barValue = shown?.block
        barKind = shown?.kind
        hasBar = !barred.isEmpty
        let foot = SheetFoot.blocks(of: blocks)
        if tree.isWritten {
            if !foot.isEmpty { tree = ViewTree(blocks: blocks + foot, root: head?.value(ViewNode.classKey) == nil ? Self.sheetRoot : head, kinds: kinds, isWritten: true) }
        } else if !unplaced.isEmpty || !foot.isEmpty {
            let itemsBlock = blocks.first(where: BlockKind.items.holds) ?? (items.isEmpty && foot.isEmpty ? nil : Self.itemsBlock)
            tree = tree.unwritten(showing: unplaced + [itemsBlock].compactMap(\.self) + foot, root: Self.sheetRoot, kinds: kinds, presses: !foot.isEmpty)
        }
        if !foot.isEmpty { partIDs = tree.partIDs(shownIn: Self.sheetPlaces) + tree.rowButtonIDs }
    }

    static func isSearch(_ block: TextBlock) -> Bool {
        block.fields.first?.key == BlockKind.field.word && block.value(BlockKind.variantKey) == searchType
    }

    public var parts: [SpotPart] {
        partIDs.compactMap { tree.node($0)?.part }
    }

    private static func cardControl(_ part: SpotPart) -> SpotPart? {
        switch part.control {
        case .toggle, .slider: part
        default: nil
        }
    }

    public var barred: Frame {
        var output = self
        output.value = barValue
        output.valueKind = barKind
        output.items = []
        return output
    }

    public var metric: TextBlock? {
        valueKind?.isReading == true ? value : nil
    }

    public var isOut: Bool {
        root?.fields.first?.key == RootKey.out
    }

    public var outputs: [TextBlock.Field] {
        isOut ? Array(root?.fields.dropFirst() ?? []) : []
    }

    public var isForm: Bool {
        root?.fields.first?.key == RootKey.form
    }

    public var progress: Double? {
        root?.number(RootKey.progress).map { min(max($0, 0), 1) }
    }

    func selecting(_ row: String?) -> Frame {
        var output = self
        output.select = row
        return output
    }

    public func withoutEffects() -> Frame {
        var output = self
        output.select = nil
        output.ends = []
        output.start = nil
        return output
    }

    public var answers: [SpotItem] {
        guard let value, let run = value.value("value") else { return items }
        let title = value.value("display") ?? run
        return [SpotItem(title: title, run: run, card: SpotState(output: self, header: SpotState(title: title)), openTitle: openTitle)]
    }

    public var searchPrompt: String? {
        searchField?.value("placeholder").map(SearchPrompt.word(placeholder:))
    }

    public var perLine: Int? {
        tree.holdsItems || searchField != nil ? columns : nil
    }

    public var showsRows: Bool {
        perLine != nil || parts.isEmpty
    }

    public var search: SearchMode {
        !tree.isWritten || searchField != nil || root?.value(ViewNode.classKey) == nil ? .local : .off
    }

    public var keepsRecent: Bool {
        !hotkeys && recents && reorderAction == nil && listColumns?.sort == nil
    }

    public var kind: SpotKind {
        if case .toggle? = control?.control { return .toggle }
        if control != nil { return .slider }
        return .list
    }

    private mutating func take(marks block: TextBlock) {
        if let end = block.value(RootKey.end) { ends.append(end) }
        start = block.value(RootKey.call) ?? start
    }

    private mutating func take(action id: String, _ block: TextBlock) {
        if id == ScriptEntry.press.name {
            openTitle = block.value("title")
            pick = AfterPress(close: block.flag("close"))
        } else if let action = CommandAction(id: id, block: block) {
            actions.append(action)
            if block.flag("close") == true { closingActions.insert(id) }
        } else if BlockKind.actionFaults(in: block).isEmpty {
            errors.append(block.firstLine)
        }
    }
}
