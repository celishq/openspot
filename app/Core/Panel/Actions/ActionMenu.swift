import Foundation

public struct ActionMenu: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public private(set) var title: String
        public fileprivate(set) var keyLabel: String
        public let action: CommandAction?
        var isQuiet = false
        public var owner: String?
        var section = MenuSection.use
        public var children: [Row] = []
        public var icon: Icon?

        func titled(_ title: String) -> Row {
            var row = self
            row.title = title
            return row
        }

        public var isDestructive: Bool {
            section == .away && owner != nil && action?.id == CardAct.delete.rawValue
        }
    }

    public struct Header: Equatable, Sendable {
        public let title: String
        public let line: Int
    }

    static let lock = Icon.symbol("lock.fill")
    static let changeTitle = "Change"
    static let setTitle = "Set"

    public static let key = "⌘K"

    private static let rowsForSearch = 3
    private static let commandLimit = 4
    private static let spotLimit = 3
    private static let lineLimit = 14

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
        didSet { movable = Self.movable(in: shown) }
    }
    public private(set) var movable: Range<Int>?
    private let found: SearchList<Row>
    public private(set) var query = ""
    public private(set) var selected = 0
    public var holdsOption = false
    private var searches = true
    static let alwaysFirst = "Always first"

    public init?(spot: Spot, item: SpotItem?, showsOpen: Bool = true, showsOwn: Bool = true, extras: [CommandAction] = [], offered: [OfferedAction] = [], trailing: [CommandAction] = [], head: ThingHead? = nil, locked: Set<String> = []) {
        self.head = head
        var rows: [Row] = []
        let keyTitle = item.flatMap { $0.records ? ($0.shortcut == Trigger.unset ? Self.setTitle : Self.changeTitle) : nil }
        if showsOpen, let title = item?.openTitle ?? keyTitle ?? spot.openTitle(hasItem: item != nil) {
            rows.append(Row(title: title, keyLabel: "⏎", action: nil, icon: item == nil && spot.soleCommand.map(locked.contains) == true ? Self.lock : nil))
        }
        let own = (showsOwn ? spot.frameActions(for: item) : []).map { Row(title: $0.title, keyLabel: $0.key?.label ?? "", action: $0, icon: locked.contains($0.id) ? Self.lock : nil) }
        let named = Set((rows + own).map(\.title))
        let added = Self.nested(extras.filter { !named.contains($0.title) }.map { Row(title: $0.title, keyLabel: $0.key?.label ?? "", action: $0, isQuiet: true, section: $0.section, icon: $0.ownID.flatMap { locked.contains($0) ? Self.lock : nil }) })
        let isCommand = { (row: Row) in if case .command = row.action?.kind { true } else { false } }
        let commands = own + added.filter(isCommand)
        let listed = item == nil ? Self.commandLimit : commands.count
        let sorted = offered.enumerated().sorted {
            ($0.element.section.order, $0.element.section.spot ?? "", $0.element.section.spot == nil ? "" : $0.element.owner, $0.offset) < ($1.element.section.order, $1.element.section.spot ?? "", $1.element.section.spot == nil ? "" : $1.element.owner, $1.offset)
        }.map(\.element)
        let rare = Set(sorted.filter(\.isSearchOnly).map { "\($0.owner) \($0.action.id)" })
        let isRare = { (row: Row) in rare.contains("\(row.owner ?? "") \(row.action?.id ?? "")") }
        let offers = Self.nested(sorted.map { Row(title: $0.action.title, keyLabel: $0.action.key?.label ?? "", action: $0.action, isQuiet: true, owner: $0.owner, section: $0.section) })
        let others = added.filter { !isCommand($0) }
        let appOffers = offers.filter { $0.section.spot == nil && !isRare($0) }
        rows += commands.prefix(listed) + appOffers.filter { $0.section == .use } + others.filter { $0.section == .use }
        rows += others.filter { $0.section == .change } + appOffers.filter { $0.section == .change }
        let last = others.filter { $0.section == .away } + appOffers.filter { $0.section == .away }
        var room = Self.lineLimit - rows.count - last.count - 1
        var counts: [String: Int] = [:]
        var hiddenOffers = offers.filter { $0.section.spot == nil && isRare($0) }
        for row in offers where row.section.spot != nil {
            let count = counts[row.owner ?? "", default: 0]
            let lines = count == 0 ? 2 : 1
            guard !isRare(row), count < Self.spotLimit, lines <= room else { hiddenOffers.append(row); continue }
            rows.append(row)
            counts[row.owner ?? ""] = count + 1
            room -= lines
        }
        rows += last
        unlisted = commands.dropFirst(listed) + hiddenOffers + trailing.map { Row(title: $0.title, keyLabel: $0.key?.label ?? "", action: $0, isQuiet: true, section: .change) }
        guard !rows.isEmpty || !unlisted.isEmpty || head != nil else { return nil }
        self.rows = rows
        shown = rows
        movable = Self.movable(in: rows)
        found = SearchList((rows + unlisted).flatMap { row in
            let named = row.section.spot.map { row.titled("\($0) › \(row.title)") } ?? row
            return [named] + row.children.map { $0.titled("\(named.title) › \($0.title)") }
        }) { SearchText(title: $0.title) }
    }

    private init(order: ContextMenuOrder) {
        head = nil
        searches = false
        rows = order.actions.enumerated().map { Row(title: $0.element.title, keyLabel: $0.offset == 0 ? "⏎" : "", action: $0.element.action) }
        unlisted = []
        shown = rows
        movable = Self.movable(in: rows)
        found = SearchList(rows) { SearchText(title: $0.title) }
    }

    public static func preview(of order: ContextMenuOrder) -> ActionMenu {
        ActionMenu(order: order)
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
        searches && (rows.count >= Self.rowsForSearch || !unlisted.isEmpty)
    }

    private static func movable(in shown: [Row]) -> Range<Int>? {
        let moving = shown.indices.filter { ActionOrder.id(of: shown[$0].action) != nil }
        guard let first = moving.first, let last = moving.last, moving.count == last - first + 1 else { return nil }
        return first..<last + 1
    }

    public var lines: Int {
        max(shown.count, miss == nil ? 0 : 1) + headers.count + (isSearchable ? 1 : 0)
    }

    public var miss: String? {
        query.isEmpty || !shown.isEmpty ? nil : "No action matches “\(query)”"
    }

    public var headRoom: CGFloat {
        head?.room ?? 0
    }

    public var isHeadAlone: Bool {
        head != nil && lines == 0
    }

    var height: CGFloat {
        height(lines: lines, dividers: dividers.count)
    }

    var fullHeight: CGFloat {
        height(lines: fullLines, dividers: Self.dividers(of: rows).count)
    }

    private func height(lines: Int, dividers: Int) -> CGFloat {
        head != nil && lines == 0 ? headRoom - SpotTokens.dividerHeight : SpotTokens.menuHeight(rows: lines, dividers: dividers) + headRoom
    }

    public var fullLines: Int {
        rows.count + Self.headers(of: rows).count + (isSearchable ? 1 : 0)
    }

    public var headers: [Header] {
        query.isEmpty ? Self.headers(of: shown) : []
    }

    func row(under header: Header) -> Int {
        header.line - headers.filter { $0.line < header.line }.count
    }

    public func line(ofShown index: Int) -> Int {
        index + headers.enumerated().filter { $0.element.line - $0.offset <= index }.count
    }

    private static func headers(of rows: [Row]) -> [Header] {
        var headers: [Header] = []
        for (index, row) in rows.enumerated() where index > 0 && (row.section.spot != rows[index - 1].section.spot || row.section.spot != nil && row.owner != rows[index - 1].owner) {
            if let title = row.section.spot { headers.append(Header(title: title, line: index + headers.count)) }
        }
        return headers
    }

    public var dividers: [Int] {
        query.isEmpty ? Self.dividers(of: shown) : []
    }

    func dividers(upTo index: Int) -> Int {
        dividers.filter { $0 <= index }.count
    }

    private static func dividers(of rows: [Row]) -> [Int] {
        rows.indices.dropFirst().filter { rows[$0].section.order != rows[$0 - 1].section.order && rows[$0].section.spot == nil }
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
        query = text
        shown = text.isEmpty ? rows : found.matching(SearchQuery(text: text)).filter { $0.children.isEmpty }
        submenu = nil
        selected = 0
    }

    public var hint: String {
        hint(stopping: { _ in false })
    }

    public func hint(stopping isRunning: (Row) -> Bool, second: [String] = []) -> String {
        var keys = footerRows.map { "\($0.keyLabel) \(isRunning($0) ? Self.stopTitle(of: $0) : $0.title)" }
        keys.insert(contentsOf: second, at: min(1, keys.count))
        return (keys + (holdsMore ? ["\(Self.key) Actions"] : [])).joined(separator: "   ")
    }

    public var holdsMore: Bool {
        rows.count + unlisted.count > footerRows.count
    }

    private var footerRows: [Row] {
        let keyed = rows.filter { !$0.keyLabel.isEmpty && !$0.isQuiet }
        let isEscape = { (row: Row) in row.action?.key == ActionKey(name: "escape") }
        return Array(keyed.filter { !isEscape($0) }.prefix(2)) + keyed.filter(isEscape)
    }

    public mutating func move(by step: Int, toEdge: Bool = false) {
        guard step != 0 else { return }
        if let submenu {
            let reach = toEdge ? submenu.rows.count : 1
            self.submenu?.selected = min(max(submenu.selected + step * reach, 0), max(submenu.rows.count - 1, 0))
        } else {
            let reach = toEdge ? shown.count : 1
            selected = min(max(selected + step * reach, 0), max(shown.count - 1, 0))
        }
    }

    public mutating func select(_ action: CommandAction) {
        submenu = nil
        if !shown.contains(where: { $0.action == action }) { search("") }
        if let row = unlisted.first(where: { $0.action == action }), !shown.contains(where: { $0.action == action }) { search(row.title) }
        selected = shown.firstIndex { $0.action == action } ?? selected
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
