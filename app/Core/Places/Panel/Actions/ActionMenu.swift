import Foundation

public struct ActionMenu: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public private(set) var title: String
        public internal(set) var keyLabel: String
        public internal(set) var action: CommandAction?
        var isQuiet = false
        public var owner: String?
        var section = MenuSection.use
        var isSearchOnly = false
        public var children: [Row] = []
        public var icon: Icon?
        var code: String?
        var number: NumberInput?

        func titled(_ title: String) -> Row {
            var row = self
            row.title = title
            return row
        }

        public var isDestructive: Bool {
            action?.isDestructive == true
        }
    }

    static let lock = Icon.symbol("lock.fill")
    static let changeTitle = "Change"
    static let setTitle = "Set"

    public static let key = "⌘K"

    private static let rowsForSearch = 3
    private static let commandLimit = 4
    private static let spotLimit = 3

    public let rows: [Row]
    private let unlisted: [Row]
    public let head: ThingHead?
    public private(set) var submenu: Submenu?

    public struct Submenu: Equatable, Sendable {
        public let parent: Int
        public let rows: [Row]
        public fileprivate(set) var selected = 0
    }
    public private(set) var shown: [Row] {
        didSet {
            movable = Self.movable(in: shown)
            lines = Self.lines(of: shown, hasSearch: isSearchable, miss: field.miss)
        }
    }
    public private(set) var lines: [MenuLine]
    private let fullLines: [MenuLine]
    public private(set) var movable: Range<Int>?
    private let found: SearchList<Row>
    public private(set) var field = MenuField.search("")
    public private(set) var selected = 0
    public var holdsOption = false
    private var searches = true
    static let alwaysFirst = "Always first"

    public init?(spot: Spot, items: [SpotItem] = [], showsOpen: Bool = true, showsOwn: Bool = true, extras: [CommandAction] = [], offered: [OfferedAction] = [], searchOnly: [CommandAction] = [], head: ThingHead? = nil, locked: Set<String> = []) {
        self.head = head ?? (items.count > 1 ? ThingHead(count: items.count) : nil)
        let item = items.count == 1 ? items[0] : nil
        var open: [Row] = []
        let keyTitle = item.flatMap { $0.records ? ($0.shortcut == Trigger.unset ? Self.setTitle : Self.changeTitle) : nil }
        if showsOpen, let title = item?.openTitle ?? keyTitle ?? spot.openTitle(hasItem: item != nil) {
            open.append(Row(title: title, keyLabel: "⏎", action: nil, icon: item == nil && spot.mainCommand.map(locked.contains) == true ? Self.lock : nil))
        }
        let own = (showsOwn ? spot.frameActions(for: items) : []).map { action in
            let declared = spot.declared(action)
            return Row(title: action.title, keyLabel: action.key?.label ?? "", action: action, icon: locked.contains(action.id) ? Self.lock : nil, code: declared?.code, number: declared?.number.filter { number in !action.carried.contains { $0.key == number.name } })
        }
        let named = Set((open + own).map(\.title))
        let added = Self.nested(extras.filter { !named.contains($0.title) }.map { Row(title: $0.title, keyLabel: $0.key?.label ?? "", action: $0, isQuiet: true, section: $0.section, icon: $0.ownID.flatMap { locked.contains($0) ? Self.lock : nil }) })
        let isCommand = { (row: Row) in if case .command = row.action?.kind { true } else { false } }
        var commands = own + added.filter(isCommand)
        if items.isEmpty {
            for index in commands.indices.dropFirst(Self.commandLimit) { commands[index].isSearchOnly = true }
        }
        let offers = Self.nested(offered.map { Row(title: $0.action.title, keyLabel: $0.action.key?.label ?? "", action: $0.action, isQuiet: true, owner: $0.owner, section: $0.section, isSearchOnly: $0.isSearchOnly) })
        let rare = Self.nested(searchOnly.map { Row(title: $0.title, keyLabel: $0.key?.label ?? "", action: $0, isQuiet: true, section: .change, isSearchOnly: true) })
        let uses = offers.filter { $0.section == .use }
        let all = Self.fitted(Self.sorted(open + commands + uses + added.filter { !isCommand($0) } + offers.filter { $0.section != .use } + rare))
        rows = all.filter { !$0.isSearchOnly }
        unlisted = all.filter(\.isSearchOnly)
        guard !rows.isEmpty || !unlisted.isEmpty || self.head != nil else { return nil }
        fullLines = Self.lines(of: rows, hasSearch: Self.needsSearch(rows, unlisted))
        lines = fullLines
        shown = rows
        movable = Self.movable(in: rows)
        found = SearchList((rows + unlisted).flatMap { row in
            let named = row.section.spot.map { row.titled("\($0) › \(row.title)") } ?? row
            return [named] + row.children.map { $0.titled("\(named.title) › \($0.title)") }
        }) { SearchText(title: $0.title, keywords: [$0.code].compactMap(\.self)) }
    }

    private init(order: ContextMenuOrder) {
        head = nil
        searches = false
        rows = order.actions.enumerated().map { Row(title: $0.element.title, keyLabel: $0.offset == 0 ? "⏎" : "", action: $0.element.action) }
        unlisted = []
        fullLines = Self.lines(of: rows, hasSearch: false)
        lines = fullLines
        shown = rows
        movable = Self.movable(in: rows)
        found = SearchList(rows) { SearchText(title: $0.title) }
    }

    public static func preview(of order: ContextMenuOrder) -> ActionMenu {
        ActionMenu(order: order)
    }

    private static func sorted(_ rows: [Row]) -> [Row] {
        let key = { (index: Int) in (rows[index].section.order, rows[index].section.spot ?? "", rows[index].section.spot == nil ? "" : rows[index].owner ?? "", index) }
        return rows.indices.sorted { key($0) < key($1) }.map { rows[$0] }
    }

    private static func fitted(_ rows: [Row]) -> [Row] {
        var rows = rows
        let own = lines(of: rows.filter { !$0.isSearchOnly && $0.section.spot == nil }, hasSearch: true)
        var room = Int((ActionMenuFrame.bounds(under: SpotTokens.panelTop).height - height(of: own)) / MenuLine.row(0).advance)
        var counts: [String: Int] = [:]
        for index in rows.indices where rows[index].section.spot != nil && !rows[index].isSearchOnly {
            let owner = rows[index].owner ?? ""
            let count = counts[owner, default: 0]
            let taken = count == 0 ? 2 : 1
            guard count < spotLimit, taken <= room else { rows[index].isSearchOnly = true; continue }
            counts[owner] = count + 1
            room -= taken
        }
        return rows
    }

    private static func nested(_ rows: [Row]) -> [Row] {
        var top: [Row] = []
        for row in rows {
            let id = row.action?.id ?? ""
            if let dot = id.lastIndex(of: "."), let index = top.firstIndex(where: { $0.owner == row.owner && $0.action?.id == String(id[..<dot]) }) {
                top[index].children.append(row)
                top[index].keyLabel = "›"
            } else {
                top.append(row)
            }
        }
        return top
    }

    public var parent: Row? {
        submenu.map { shown[$0.parent] }
    }

    public mutating func enterSelected() -> Bool {
        guard submenu == nil, shown.indices.contains(selected), !shown[selected].children.isEmpty else { return false }
        submenu = Submenu(parent: selected, rows: shown[selected].children)
        return true
    }

    public mutating func back() -> Bool {
        guard submenu != nil else { return false }
        submenu = nil
        return true
    }

    public mutating func point(at index: Int) {
        guard shown.indices.contains(index) else { return }
        if submenu?.parent == index { return }
        selected = index
        submenu = nil
        _ = enterSelected()
    }

    public mutating func pointSubmenu(at index: Int) {
        guard let rows = submenu?.rows, rows.indices.contains(index), submenu?.selected != index else { return }
        submenu?.selected = index
    }

    public var isSearchable: Bool {
        searches && Self.needsSearch(rows, unlisted)
    }

    private static func needsSearch(_ rows: [Row], _ unlisted: [Row]) -> Bool {
        rows.count >= rowsForSearch || !unlisted.isEmpty || rows.contains { $0.number != nil }
    }

    private static func movable(in shown: [Row]) -> Range<Int>? {
        let moving = shown.indices.filter { ActionOrder.id(of: shown[$0].action) != nil }
        guard let first = moving.first, let last = moving.last, moving.count == last - first + 1 else { return nil }
        return first..<last + 1
    }

    private static func lines(of rows: [Row], hasSearch: Bool, miss: String? = nil) -> [MenuLine] {
        var lines: [MenuLine] = hasSearch ? [.search] : []
        for (index, row) in rows.enumerated() {
            if miss == nil, index > 0 {
                let above = rows[index - 1]
                if let title = row.section.spot {
                    if row.section != above.section || row.owner != above.owner { lines.append(.title(title, above: index)) }
                } else if row.section != above.section {
                    lines.append(.divider(above: index))
                }
            }
            lines.append(.row(index))
        }
        return rows.isEmpty ? lines + [miss].compactMap { $0.map(MenuLine.miss) } : lines
    }

    public var headRoom: CGFloat {
        head?.room ?? 0
    }

    public var isHeadAlone: Bool {
        head != nil && lines.isEmpty
    }

    var height: CGFloat {
        height(of: lines)
    }

    var fullHeight: CGFloat {
        height(of: fullLines)
    }

    private func height(of lines: [MenuLine]) -> CGFloat {
        head != nil && lines.isEmpty ? headRoom - SpotTokens.dividerHeight : Self.height(of: lines) + headRoom
    }

    private static func height(of lines: [MenuLine]) -> CGFloat {
        max(lines.reduce(0) { $0 + $1.advance } - SpotTokens.menuRowGap, 0) + 2 * SpotTokens.menuPadding
    }

    func action(on key: ActionKey) -> CommandAction? {
        (rows + unlisted).lazy.compactMap(\.action).first { $0.key == key }
    }

    public var selectedRow: Row? {
        if let submenu { return submenu.rows.indices.contains(submenu.selected) ? submenu.rows[submenu.selected] : nil }
        return shown.indices.contains(selected) ? shown[selected] : nil
    }

    public mutating func search(_ text: String) {
        guard text != query else { return }
        turn(to: field.holding(text))
    }

    public var hint: String {
        hint(stopping: { _ in false })
    }

    public func hint(stopping isRunning: (Row) -> Bool) -> String {
        HintWords(groups(stopping: isRunning)).text
    }

    func groups(stopping isRunning: (Row) -> Bool, second: [HintWords.Group] = []) -> [HintWords.Group] {
        var keys = footerRows.map { HintWords.Group(key: $0.keyLabel, words: isRunning($0) ? Self.stopTitle(of: $0) : $0.title) }
        keys.insert(contentsOf: second, at: min(1, keys.count))
        return keys + (holdsMore ? [HintWords.Group(key: Self.key, words: "Actions")] : [])
    }

    public var holdsMore: Bool {
        rows.count + unlisted.count > footerRows.count
    }

    private var footerRows: [Row] {
        let keyed = rows.filter { !$0.keyLabel.isEmpty && !$0.isQuiet }
        let isEscape = { (row: Row) in row.action?.key == ActionKey(name: "escape") }
        return Array(keyed.filter { !isEscape($0) }.prefix(2)) + keyed.filter(isEscape)
    }

    public mutating func move(by step: Int, toEdge: Bool = false, isRepeat: Bool = false) {
        guard step != 0 else { return }
        if let submenu {
            self.submenu?.selected = Self.moved(submenu.selected, by: step, in: submenu.rows.count, toEdge: toEdge, isRepeat: isRepeat)
        } else {
            selected = Self.moved(selected, by: step, in: shown.count, toEdge: toEdge, isRepeat: isRepeat)
        }
    }

    private static func moved(_ selected: Int, by step: Int, in count: Int, toEdge: Bool, isRepeat: Bool) -> Int {
        let last = max(count - 1, 0)
        let target = min(max(selected + step * (toEdge ? count : 1), 0), last)
        guard target == selected, !toEdge, !isRepeat else { return target }
        return step > 0 ? 0 : last
    }

    public mutating func select(_ action: CommandAction) {
        submenu = nil
        if !shown.contains(where: { $0.action == action }) { search("") }
        if let row = unlisted.first(where: { $0.action == action }), !shown.contains(where: { $0.action == action }) { search(row.title) }
        selected = shown.firstIndex { $0.action == action } ?? selected
    }

    mutating func asksForNumber() -> Bool {
        guard isSearchable, submenu == nil, let row = selectedRow, row.number?.isOnly == true, row.icon != Self.lock else { return false }
        turn(to: .number(of: row, text: ""))
        return true
    }

    mutating func leaveNumber() {
        if field.isNumber { turn(to: .search("")) }
    }

    mutating func takeField(of other: ActionMenu) {
        guard case .number(let row, let text) = other.field else { return search(other.query) }
        guard let same = (rows + unlisted).first(where: { $0.action?.id == row.action?.id && $0.number == row.number }) else { return }
        turn(to: .number(of: same, text: text))
    }

    private mutating func turn(to next: MenuField) {
        field = next
        submenu = nil
        selected = 0
        shown = switch next {
        case .number(let row, let text): row.given(number: text)
        case .search(""): rows
        case .search(let text): Self.found(text, in: rows + unlisted, named: found.matching(SearchQuery(text: text)).filter { $0.children.isEmpty })
        }
    }

    public mutating func press() -> Row? {
        guard let row = selectedRow else { return nil }
        if !row.children.isEmpty {
            _ = enterSelected()
            return nil
        }
        return row
    }

    public var putsFirst: Bool {
        guard holdsOption, case .take = selectedRow?.action?.kind else { return false }
        return true
    }

    public func title(of row: Row, isRunning: Bool = false) -> String {
        if isRunning { return Self.stopTitle(of: row) }
        if putsFirst, row == selectedRow { return "\(row.title) · \(Self.alwaysFirst)" }
        return row.title
    }

    private static func stopTitle(of row: Row) -> String {
        row.action == nil ? "Stop" : "Stop \(row.title)"
    }
}
