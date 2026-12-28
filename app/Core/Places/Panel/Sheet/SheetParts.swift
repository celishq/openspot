import CoreGraphics
import Foundation

public struct SheetParts: Equatable, Sendable {
    public struct Nudge: Equatable, Sendable {
        public let step: Int
        public let serial: Int

        public static let rest = Nudge(step: 0, serial: 0)
    }

    public struct MenuOpening: Equatable, Sendable {
        public let part: String
        public let serial: Int
    }

    static let firstGeneration = 0

    private var shown: [String]
    public private(set) var generation = Self.firstGeneration
    public private(set) var answered = 0
    public private(set) var showsRows: Bool
    public private(set) var holdsParts: Bool
    public private(set) var tree: ViewTree
    public private(set) var height: CGFloat
    private var listHeight: CGFloat?
    public private(set) var pictureTimes: [String: Double]
    public private(set) var rows: [[String]]
    public private(set) var picks: [String: SpotItem]
    private var focusLines = FocusLines()
    public private(set) var foot: [String] = []
    private var footRow: String?
    public private(set) var selected: String?
    public private(set) var top: SheetTop
    public private(set) var variants: Set<Style.Variant>

    public init(output: Frame, variants: Set<Style.Variant> = [.sheet, .dark], row: String? = nil) {
        let every = output.parts
        holdsParts = !every.isEmpty
        footRow = row
        foot = output.tree.foot(of: row)
        shown = holdsParts ? output.tree.partIDs(shownIn: [variants], adding: foot) : []
        self.variants = variants
        showsRows = output.showsRows
        tree = output.tree
        top = SheetTop(showsRows: showsRows, search: output.search, header: 0)
        height = 0
        pictureTimes = Self.pictureTimes(of: every)
        rows = output.rows
        picks = output.picks
        place()
    }

    public var parts: [SpotPart] {
        shown.compactMap(part)
    }

    public var isResizable: Bool {
        parts.contains(where: \.isMultiline)
    }

    private func part(_ id: String) -> SpotPart? {
        tree.node(id)?.part
    }

    private static func pictureTimes(of parts: [SpotPart]) -> [String: Double] {
        var times: [String: Double] = [:]
        for part in parts {
            if case .image(let path) = part.control { times[path] = PictureFile(path: path).changed }
        }
        return times
    }

    private static func height(of tree: ViewTree, adding foot: [String], shownIn variants: Set<Style.Variant>, room: CGFloat, list: CGFloat?) -> CGFloat {
        tree.height(in: SpotTokens.partsWidth, variants: variants, known: KnownSizes(list: list), adding: foot).map { min($0, room) } ?? room
    }

    mutating func fit(_ list: ItemList) {
        let height = list.lines.height
        guard tree.holdsItems, height != listHeight else { return }
        listHeight = height
        place()
    }

    mutating func place(top: SheetTop? = nil) {
        if let top { self.top = top }
        height = holdsParts ? Self.height(of: tree, adding: foot, shownIn: variants, room: self.top.partsRoom, list: listHeight) : 0
        focusLines = FocusLines(of: tree, parts: Set(shown), in: variants, adding: foot)
    }

    mutating func showFoot(of row: String?) {
        footRow = row
        let next = tree.foot(of: row)
        guard next != foot else { return }
        foot = next
        shown = tree.partIDs(shownIn: [variants], adding: foot)
        place()
    }

    mutating func show(in variants: Set<Style.Variant>) {
        guard variants != self.variants else { return }
        self.variants = variants
        shown = tree.partIDs(shownIn: [variants], adding: foot)
        place()
    }

    public var inputs: [TextBlock.Field] {
        tree.partIDs(shownIn: Frame.sheetPlaces, adding: foot).compactMap { id in part(id)?.value.map { .init(key: id, value: $0) } }
    }

    public var hint: HintWords {
        hint(stopping: { _ in false })
    }

    public func hint(escape: String = "Close", stopping isRunning: (SpotPart) -> Bool, actions: Bool = false, peek: HintWords.Group? = nil) -> HintWords {
        let keys = parts.compactMap { part in part.key.map { HintWords.Group(key: $0.label, words: isRunning(part) ? "Stop" : part.label) } } + [peek].compactMap { $0 }
        if actions { return HintWords(keys + [HintWords.Group(key: ActionMenu.key, words: "Actions")]) }
        let close = parts.contains { $0.key == ActionKey(name: "escape") } ? [] : [HintWords.Group(key: "Esc", words: escape)]
        return HintWords(keys + close)
    }

    public var drawsKeys: Bool {
        showsRows && parts.contains { $0.key != nil }
    }

    public var takesArrows: Bool {
        !showsRows && !focusLines.isEmpty
    }

    public var scrollsByArrows: Bool {
        !showsRows && focusLines.isEmpty
    }

    public var focusOrder: [SpotPart] {
        focusLines.order.compactMap(part)
    }

    public func keepsIconColumn(_ part: SpotPart) -> Bool {
        part.showsWords && part.icon == nil && !part.fillsHeight && parts.contains { $0.icon != nil && !$0.fillsHeight }
    }

    public var selectedPart: SpotPart? {
        let order = focusLines.order
        if let selected, order.contains(selected) { return part(selected) }
        guard takesArrows else { return nil }
        return (order.first { part($0)?.isEditable == true } ?? order.first).flatMap(part)
    }

    var peekedField: SpotItem? {
        guard let part = selectedPart, part.isEditable, let node = tree.node(part.id), node.block.children.contains(where: BlockKind.peek.holds) else { return nil }
        return SpotItem(title: part.title ?? "", run: part.id, peek: node.block.children)
    }

    public mutating func move(by step: Int, toEdge: Bool = false) {
        guard let current = selectedPart, let next = focusLines.along(from: current.id, by: step, toEdge: toEdge) else { return }
        selected = next
    }

    @discardableResult
    public mutating func moveLine(by lines: Int) -> Bool {
        guard let current = selectedPart else { return false }
        switch focusLines.across(from: current.id, by: lines, stopsAtRows: showsRows) {
        case .part(let id): selected = id
        case .rows: selected = nil
        case nil: return false
        }
        return true
    }

    @discardableResult
    public mutating func leaveRows(upward: Bool = false) -> Bool {
        guard showsRows, let next = focusLines.besideRows(above: upward) else { return false }
        selected = next
        return true
    }

    public mutating func focus(_ id: String) {
        guard focusLines.contains(id) else { return }
        selected = id
    }

    public mutating func focusEdge(last: Bool) -> Bool {
        let order = focusOrder
        let main = order.first { $0.key == ActionKey(name: "return", isCommand: true) }
        guard let part = last ? main ?? order.last : order.first, part.id != selected else { return false }
        selected = part.id
        return true
    }

    public func differsOnlyInSelection(from other: SheetParts) -> Bool {
        var same = self
        same.selected = other.selected
        return same == other
    }

    func changedParts(from other: SheetParts) -> [String]? {
        var same = self
        same.tree = other.tree
        same.generation = other.generation
        guard same == other else { return nil }
        return tree.changedParts(from: other.tree)
    }

    public var isSelectionMoved: Bool {
        selected != nil
    }

    public mutating func clearSelection() {
        selected = nil
    }

    @discardableResult
    public mutating func set(_ value: String, of id: String) -> Int {
        tree.set(value, of: id)
        return advance()
    }

    @discardableResult
    public mutating func advance() -> Int {
        generation += 1
        return generation
    }

    @discardableResult
    public mutating func take(_ output: Frame, answering generation: Int, keeping id: String? = nil) -> Bool {
        let every = output.parts
        guard generation == self.generation, !every.isEmpty else { return false }
        let kept = id.flatMap(part)?.value
        showsRows = output.showsRows
        tree = output.tree
        if let id, let kept { tree.set(kept, of: id) }
        foot = tree.foot(of: footRow)
        shown = tree.partIDs(shownIn: [variants], adding: foot)
        pictureTimes = Self.pictureTimes(of: every)
        rows = output.rows
        picks = output.picks
        place()
        answered = generation
        return true
    }
}
