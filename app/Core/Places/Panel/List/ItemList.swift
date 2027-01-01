import Foundation

public struct ItemList: Equatable, Sendable {
    public static let recentLimit = 100

    private var typed: ListSearch
    public private(set) var prompt: String?
    public private(set) var recent: [String]
    private var keepsRecent = true
    private(set) var weights: PickWeights
    public private(set) var shown: [SpotItem] = []
    private var topCount = 0
    private var bottomCount = 0
    public private(set) var hasFiles = false
    public private(set) var sectionStarts: [String: String] = [:]
    private var edges = RowGroup.Edges()
    public private(set) var selected = 0
    public private(set) var perLine = 1
    private var hasHotkeys = false
    public private(set) var opensPeek = false
    public private(set) var reorderAction: String?
    public private(set) var columns: ListColumns?
    private var widths = ColumnWidths()
    public private(set) var picked: RowSelection?
    private var mayGoOn = false
    public private(set) var sorting = ListSorting()
    private var numbers: [String: Int] = [:]
    public static let hotkeyCount = 9
    public private(set) var isWhole = false
    public private(set) var landedSearches = 0
    public private(set) var isLoading = false
    public private(set) var loadingWords: String?
    public private(set) var hasFailed = false
    private(set) var all: [SpotItem] {
        didSet { takingItems = all.compactMap(TakingItem.init) }
    }
    private(set) var takingItems: [TakingItem] = []
    private(set) var searchIndex = SearchIndex()
    private var pinnedAbove: [SpotItem] = []
    private var pinnedBelow: [SpotItem] = []
    private var holdsFiles = false
    private var narrowings: [Narrowing] = []
    private var beforeQuery: BeforeQuery?
    private var holdsBeforeQuery = false
    private var newRow: SpotItem?
    private var makesFromSearch = false
    private var leaving: [String: Leave] = [:]
    public private(set) var isScrolledToTop = true
    public private(set) var isScrolledToEnd = true
    public private(set) var nudge = SheetParts.Nudge.rest

    private struct BeforeQuery: Equatable, Sendable {
        let items: [SpotItem]
        let index: SearchIndex
    }

    private enum Leave: Equatable, Sendable {
        case waits, ends
    }

    fileprivate struct Narrowing: Equatable, Sendable {
        let query: SearchQuery
        let matches: [Int]
    }

    public init(items: [SpotItem] = [], recent: [String] = [], search: SearchMode = .local, prompt: String? = nil) {
        typed = ListSearch(search)
        self.prompt = prompt
        all = items
        takingItems = items.compactMap(TakingItem.init)
        self.recent = recent
        weights = PickWeights(recent)
        reindex()
        refresh()
        selected = firstSelectable
    }

    public var search: SearchMode {
        typed.mode
    }

    public var query: String {
        typed.text
    }

    public var isFinding: Bool {
        typed.isFinding
    }

    public var isWaiting: Bool {
        if case .answer = typed.wait { true } else { false }
    }

    public var isSearching: Bool {
        typed.wait == .answer(narrows: true)
    }

    public var holdsItems: Bool {
        !all.isEmpty
    }

    public func findsSameRows(as other: ItemList) -> Bool {
        all == other.all && recent == other.recent && search == other.search && newRow == other.newRow && makesFromSearch == other.makesFromSearch && leaving == other.leaving
    }

    public var lineCount: Int {
        shown.count + sectionStarts.count
    }

    public var sectionCount: Int {
        perLine == 1 ? sectionStarts.count : 0
    }

    private var headingCount: Int {
        perLine == 1 ? edges.headings : 0
    }

    public var lines: ListLines {
        ListLines(rows: lineCount, perLine: perLine, setsApart: setsApart, sections: sectionCount, headings: headingCount)
    }

    public func run(at index: Int) -> String? {
        shown.indices.contains(index) ? shown[index].run : nil
    }

    public var lastRun: String? {
        all.last { $0.pin == nil }?.run
    }

    public var selectedItem: SpotItem? {
        shown.indices.contains(selected) && shown[selected].isSelectable ? shown[selected] : nil
    }

    private var firstSelectable: Int {
        (query.isEmpty ? shown.firstIndex { $0.isSelectable && $0.startsSelected } : nil) ?? shown.firstIndex { $0.isSelectable && !$0.isHeading } ?? shown.firstIndex(where: \.isSelectable) ?? 0
    }

    private func selectable(from start: Int, by step: Int, until end: Int? = nil) -> Int? {
        var index = start
        while shown.indices.contains(index) {
            if shown[index].isSelectable { return index }
            if index == end { return nil }
            index += step
        }
        return nil
    }

    @discardableResult
    public mutating func search(_ text: String, narrows: Bool = true) -> Bool {
        guard text != query, search != .off else { return false }
        begin(text, narrows: narrows)
        return true
    }

    @discardableResult
    mutating func dropLink() -> Bool {
        guard search == .local, Clipboard.link(in: query) != nil else { return false }
        return search("")
    }

    @discardableResult
    public mutating func beginFinding(_ text: String) -> Bool {
        guard text != query, search == .local else { return false }
        typed = .local(text, isFinding: true)
        return true
    }

    public mutating func landFinding() {
        guard isFinding else { return }
        typed = .local(query)
        refresh()
        selected = firstSelectable
        landedSearches += 1
    }

    public func found() -> Found {
        SearchRanks.meter?.add()
        let narrowings = narrowed()
        return Found(query: query, base: all, recent: recent, narrowings: narrowings, rows: rows(of: matches(of: narrowings)))
    }

    public mutating func take(_ found: Found) {
        guard isFinding, found.query == query else { return }
        typed = .local(query)
        if found.base == all, found.recent == recent {
            narrowings = found.narrowings
            show(found.rows)
        } else {
            refresh()
        }
        selected = firstSelectable
        landedSearches += 1
    }

    public struct Found: Sendable {
        fileprivate let query: String
        fileprivate let base: [SpotItem]
        fileprivate let recent: [String]
        fileprivate let narrowings: [Narrowing]
        fileprivate let rows: Shown
    }

    public func differsOnlyInText(from other: ItemList) -> Bool {
        guard typed.differsOnlyInText(from: other.typed) else { return false }
        var same = self
        same.typed = other.typed
        same.selected = other.selected
        return same == other
    }

    public mutating func selectFirst() {
        selected = firstSelectable
    }

    private mutating func begin(_ text: String, narrows: Bool) {
        if search == .script, !holdsBeforeQuery, let beforeQuery, !beforeQuery.items.isEmpty {
            all = beforeQuery.items
            searchIndex = beforeQuery.index
            holdsBeforeQuery = true
            pin()
        }
        typed = typed.typing(text, narrows: narrows)
        refresh()
        selected = firstSelectable
        if !isWaiting { landedSearches += 1 }
    }

    public mutating func take(new action: CommandAction?, takesText: Bool = false) {
        if takesText != makesFromSearch {
            makesFromSearch = takesText
            if search == .local, !query.isEmpty { refresh() }
        }
        let newRow = action.map { SpotItem(title: $0.title, run: SpotItem.newRun, picture: .symbol("plus"), shortcut: $0.key?.text) }
        guard newRow != self.newRow else { return }
        let rows = shown.filter { !$0.isNewRow }
        self.newRow = newRow
        show(Shown(items: rows, hasFiles: hasFiles))
    }

    public mutating func take(prompt: String?) {
        if prompt != self.prompt { self.prompt = prompt }
    }

    public mutating func take(search: SearchMode) {
        guard search != self.search else { return }
        typed = ListSearch(search, text: query)
        reindex()
        refresh()
    }

    public mutating func answer(_ items: [SpotItem], to text: String) {
        guard text == query else { return }
        land(text)
        replace(items)
    }

    public mutating func land(_ text: String) {
        guard text == query, typed.wait != .over else { return }
        typed = typed.waiting(.over)
        landedSearches += 1
    }

    public mutating func stopWaiting(for text: String) {
        guard text == query else { return }
        if isWaiting { typed = typed.waiting(.failed) }
        sorting.fail(backTo: columns?.sort)
    }

    public mutating func beginLoading(saying words: String? = nil) {
        isLoading = true
        loadingWords = words
        hasFailed = false
    }

    public mutating func stopLoading() {
        isLoading = false
        loadingWords = nil
    }

    public mutating func loadFailed() {
        isLoading = false
        loadingWords = nil
        hasFailed = true
        sorting.fail(backTo: columns?.sort)
    }

    public struct Rows: Sendable {
        fileprivate let items: [SpotItem]
        fileprivate let base: [SpotItem]
        fileprivate let search: SearchMode
        fileprivate var new: ArraySlice<SpotItem>
        let index: SearchIndex?
    }

    public func ready(_ items: [SpotItem], search: SearchMode) -> Rows {
        guard items != all else { return Rows(items: all, base: all, search: search, new: [], index: nil) }
        return Rows(items: items, base: all, search: search, new: items[...], index: Self.index(of: items, search: search))
    }

    public mutating func append(_ items: [SpotItem]) {
        let held = Set(all.map(\.run))
        let new = items.filter { !held.contains($0.run) }
        guard !new.isEmpty else {
            isWhole = true
            return
        }
        var rows = ready(all + new, search: search)
        rows.new = new[...]
        replace(rows)
    }

    public mutating func replace(_ items: [SpotItem]) {
        replace(ready(items, search: search))
    }

    public mutating func replace(_ rows: Rows) {
        guard rows.base == all, rows.search == search else { return replace(ready(rows.items, search: search)) }
        defer { landSort() }
        let run = selectedItem?.run
        let wasFirst = selected <= firstSelectable && !(selectedItem?.isHeading == true && shown.contains { $0.isSelectable && !$0.isHeading })
        isWhole = false
        isLoading = false
        loadingWords = nil
        hasFailed = false
        if let index = rows.index {
            all = rows.items
            widenColumns(for: rows.new)
            searchIndex = index
            holdsBeforeQuery = search == .script && query.isEmpty
            if holdsBeforeQuery { beforeQuery = BeforeQuery(items: all, index: index) }
            pin()
            narrowings = []
        }
        let hasEnded = holdsEndedLeave
        if hasEnded { leaving = leaving.filter { $0.value == .waits } }
        let isAll = !mayGoOn && (search != .script || query.isEmpty)
        picked?.meet(all, isAll: isAll)
        if rows.index != nil || hasEnded { refresh() }
        guard !wasFirst else {
            selected = firstSelectable
            return
        }
        let kept = shown.firstIndex { $0.run == run } ?? min(selected, max(shown.count - 1, 0))
        selected = selectable(from: kept, by: -1) ?? firstSelectable
    }

    @discardableResult
    public mutating func select(run: String) -> Bool {
        landFinding()
        guard let row = shown.firstIndex(where: { $0.run == run && $0.isSelectable }) else { return false }
        selected = row
        return true
    }

    @discardableResult
    public mutating func reveal(run: String) -> Bool {
        let holdsRun = all.contains { $0.run == run && $0.isSelectable }
        if holdsRun { dropLink() }
        if select(run: run) { return true }
        guard search == .local, !query.isEmpty, holdsRun else { return false }
        search("")
        return select(run: run)
    }

    mutating func leave(run: String) {
        guard leaving[run] == nil, let row = shown.firstIndex(where: { $0.run == run }) else { return }
        let wasSelected = row == selected
        let kept = selectedItem?.run
        leaving[run] = .waits
        refresh()
        guard wasSelected else {
            if let kept { select(run: kept) }
            return
        }
        let next = shown.indices.contains(row) && shown[row].pin == nil ? row : row - 1
        selected = selectable(from: next, by: -1) ?? firstSelectable
    }

    mutating func comeBack(run: String) {
        guard leaving.removeValue(forKey: run) != nil else { return }
        refresh()
        select(run: run)
    }

    var holdsEndedLeave: Bool {
        leaving.values.contains(.ends)
    }

    mutating func settleLeaves() {
        if holdsEndedLeave { replace(all) }
    }

    mutating func endLeave(run: String) {
        if leaving[run] != nil { leaving[run] = .ends }
    }

    public var setsApart: Bool {
        perLine == 1 && bottomCount > 0 && shown.count > topCount + bottomCount
    }

    public var topRows: RowGroup {
        RowGroup(.top, items: shown[..<topCount])
    }

    public var bottomRows: RowGroup {
        RowGroup(.bottom, items: shown[(shown.count - bottomCount)...])
    }

    public var scrollingRows: RowGroup {
        RowGroup(.scrolling, items: scrolling, sections: sectionStarts, edges: edges)
    }

    private var scrolling: ArraySlice<SpotItem> {
        shown[topCount..<(shown.count - bottomCount)]
    }

    public mutating func move(by step: Int, toEdge: Bool = false) {
        landFinding()
        let start = selected / perLine * perLine
        let target = toEdge ? (step > 0 ? start + perLine - 1 : start) : selected + step
        let clamped = min(max(target, 0), max(shown.count - 1, 0))
        let found = toEdge ? selectable(from: clamped, by: clamped > selected ? -1 : 1, until: selected) : selectable(from: clamped, by: step < 0 ? -1 : 1)
        selected = found ?? selected
    }

    public mutating func take(perLine: Int) {
        self.perLine = max(perLine, 1)
    }

    public mutating func take(_ shape: ListShape) {
        take(search: shape.search)
        take(perLine: shape.perLine)
        take(hotkeys: shape.hotkeys)
        take(keepsRecent: shape.keepsRecent)
        if opensPeek != shape.opensPeek { opensPeek = shape.opensPeek }
        if reorderAction != shape.reorderAction { reorderAction = shape.reorderAction }
        take(columns: shape.columns)
        if shape.picksMany != (picked != nil) { picked = shape.picksMany ? RowSelection() : nil }
        if mayGoOn != shape.mayGoOn { mayGoOn = shape.mayGoOn }
    }

    mutating func turn(_ item: SpotItem) {
        select(run: item.run)
        picked?.turn(item)
    }

    mutating func addRows(by lines: Int, toEdge: Bool = false) {
        let start = selected
        moveLine(by: lines, toEdge: toEdge)
        guard shown.indices.contains(start) else { return }
        picked?.add(shown[min(start, selected)...max(start, selected)])
    }

    mutating func pickAll() {
        picked?.add(shown)
    }

    mutating func drop(picked runs: Set<String>) {
        picked?.drop(runs)
    }

    @discardableResult
    mutating func clearPicked() -> Bool {
        guard picked?.items.isEmpty == false else { return false }
        picked?.clear()
        return true
    }

    mutating func take(columns next: ListColumns?) {
        guard next != columns else { return }
        let isSame = next?.all == columns?.all
        columns = next
        if !isSame { widths = ColumnWidths() }
        widenColumns(for: isSame ? [] : all[...])
    }

    private mutating func widenColumns(for items: ArraySlice<SpotItem>) {
        guard let columns, let measure = TextWidth.measure else { return }
        widths.widen(for: columns, items: items, title: { measure($0, .detail).rounded(.up) + SpotTokens.columnSlack }) { measure($0, nil).rounded(.up) + SpotTokens.columnSlack }
    }

    func tableWidth(outOf steps: [CGFloat]) -> CGFloat? {
        guard perLine == 1, let columns else { return nil }
        let sides = 2 * SpotTokens.padding + markRoom
        return widths.width(of: columns, outOf: steps.map { $0 - sides }) + sides
    }

    private var markRoom: CGFloat {
        picked == nil ? 0 : SpotTokens.rowCheck + SpotTokens.wordsGap
    }

    public func look(in width: CGFloat) -> ListLook {
        guard perLine == 1, let columns else { return .plain }
        return widths.table(of: columns, in: width - markRoom).map(ListLook.table) ?? .plain
    }

    mutating func sort(by key: String) -> Bool {
        guard let columns, columns.sort != nil, columns.all.contains(where: { $0.key == key }) else { return false }
        sorting.ask(columns.sorted(by: key, after: sorting.asked))
        return true
    }

    private mutating func landSort() {
        guard sorting.land() else { return }
        selected = firstSelectable
        landedSearches += 1
    }

    private mutating func take(keepsRecent: Bool) {
        guard keepsRecent != self.keepsRecent else { return }
        self.keepsRecent = keepsRecent
        weigh()
    }

    private mutating func weigh() {
        weights = PickWeights(keepsRecent ? recent : [])
        narrowings = []
        refresh()
    }

    public var isMovable: Bool {
        reorderAction != nil && query.isEmpty && perLine == 1 && headingCount == 0
    }

    public func drag(of run: String) -> RowDrag<RowGroup.Line>? {
        guard isMovable, let item = scrolling.first(where: { $0.run == run }), item.isSelectable, !item.isNewRow else { return nil }
        return scrollingRows.drag(of: run)
    }

    mutating func apply(_ move: RowMove) {
        guard let from = all.firstIndex(where: { $0.run == move.item }), all.contains(where: { $0.run == move.neighbour }) else { return }
        let selection = selectedItem?.run
        var items = all
        let item = items.remove(at: from)
        guard let place = items.firstIndex(where: { $0.run == move.neighbour }) else { return }
        let end = if case .after = move.place { place + 1 } else { place }
        items.insert(item.placed(in: items[place].section), at: end)
        guard items != all else { return }
        replace(items)
        if let selection { select(run: selection) }
    }

    public mutating func take(hotkeys: Bool) {
        guard hotkeys != hasHotkeys else { return }
        hasHotkeys = hotkeys
        number(shown.filter { !$0.isNewRow })
    }

    public func number(of run: String) -> Int? {
        numbers[run]
    }

    public func item(numbered number: Int) -> SpotItem? {
        shown.first { numbers[$0.run] == number }
    }

    private mutating func number(_ items: [SpotItem]) {
        let keyed = hasHotkeys ? items.lazy.filter { $0.isSelectable && !$0.isHeading && $0.hides?.contains(ScriptEntry.press.name) != true }.prefix(Self.hotkeyCount) : []
        numbers = Dictionary(uniqueKeysWithValues: keyed.enumerated().map { ($1.run, $0 + 1) })
    }

    public var isOnFirstLine: Bool {
        !shown.prefix(selected / perLine * perLine).contains(where: \.isSelectable)
    }

    public var isOnLastLine: Bool {
        !shown.dropFirst((selected / perLine + 1) * perLine).contains(where: \.isSelectable)
    }

    public mutating func moveLine(by lines: Int, toEdge: Bool = false) {
        landFinding()
        guard !toEdge else {
            let lastLine = (max(shown.count, 1) - 1) / perLine
            let edge = min((lines > 0 ? lastLine * perLine : 0) + selected % perLine, max(shown.count - 1, 0))
            selected = selectable(from: edge, by: edge > selected ? -1 : 1, until: selected) ?? selected
            return
        }
        let target = selected + lines * perLine
        guard target >= 0, !shown.isEmpty else { return }
        let lastLine = (shown.count - 1) / perLine
        guard target < shown.count || selected / perLine < lastLine else { return }
        let next = min(target, shown.count - 1)
        let toward = lines < 0 ? -1 : 1
        selected = selectable(from: next, by: toward * perLine) ?? selectable(from: next, by: toward) ?? selected
    }

    public mutating func moveOrScroll(by lines: Int, toEdge: Bool = false, isRepeat: Bool = false) {
        let before = selected
        moveLine(by: lines, toEdge: toEdge)
        guard selected == before, !shown.isEmpty else { return }
        let isDown = lines > 0
        if !(isDown ? isScrolledToEnd : isScrolledToTop) { return scroll(by: toEdge ? lines * lineCount : lines) }
        guard !isRepeat, !toEdge else { return }
        let far = isDown ? selectable(from: 0, by: 1) : selectable(from: shown.count - 1, by: -1)
        if let far, far != selected {
            selected = far
        } else {
            scroll(by: isDown ? -lineCount : lineCount)
        }
    }

    private mutating func scroll(by lines: Int) {
        nudge = SheetParts.Nudge(step: lines, serial: nudge.serial + 1)
    }

    public func isScrolled(toTop: Bool, toEnd: Bool) -> Bool {
        isScrolledToTop == toTop && isScrolledToEnd == toEnd
    }

    public mutating func scrolled(toTop: Bool, toEnd: Bool) {
        isScrolledToTop = toTop
        isScrolledToEnd = toEnd
    }

    public mutating func remember(_ item: SpotItem) {
        recent = Array(([item.run] + recent).prefix(Self.recentLimit))
        weigh()
    }

    private static func index(of items: [SpotItem], search: SearchMode) -> SearchIndex {
        search == .off ? SearchIndex() : SearchIndex(items.map(\.searchText))
    }

    private mutating func reindex() {
        searchIndex = Self.index(of: all, search: search)
        pin()
    }

    private mutating func pin() {
        pinnedAbove = all.filter { $0.pin == .top }
        pinnedBelow = all.filter { $0.pin == .bottom }
        holdsFiles = all.contains { $0.file != nil }
    }

    private mutating func refresh() {
        guard search == .local else {
            narrowings = []
            guard let found = onHand() else { return }
            return show(found)
        }
        narrowings = narrowed()
        show(matches(of: narrowings))
    }

    private func onHand() -> [Int]? {
        guard isWaiting, !query.isEmpty else { return Array(all.indices) }
        guard isSearching else { return nil }
        let matches = SearchQuery(text: query).ranking(searchIndex, among: Array(all.indices)) { weights.weight(of: all[$0].run) }.sorted()
        return matches.isEmpty && !shown.isEmpty ? nil : matches
    }

    private func matches(of narrowings: [Narrowing]) -> [Int] {
        let linked = searchIndex.holding(link: query)
        return linked.isEmpty ? narrowings.last?.matches ?? [] : linked
    }

    private func narrowed() -> [Narrowing] {
        var narrowings = narrowings
        let next = SearchQuery(text: query)
        while let last = narrowings.last, !next.text.hasPrefix(last.query.text) { narrowings.removeLast() }
        if narrowings.last?.query.text != next.text {
            let among = narrowings.last.flatMap { $0.query.narrows(to: next) ? $0.matches : nil } ?? Array(all.indices)
            narrowings.append(Narrowing(query: next, matches: next.ranking(searchIndex, among: among) { weights.weight(of: all[$0].run) }))
        }
        return narrowings
    }

    fileprivate struct Shown: Sendable {
        let items: [SpotItem]
        let hasFiles: Bool
    }

    private func rows<Offsets: Collection<Int>>(of found: Offsets) -> Shown {
        guard leaving.isEmpty else { return staying(of: found.filter { leaving[all[$0].run] == nil }) }
        if pinnedAbove.isEmpty, pinnedBelow.isEmpty, found.count == all.count, found.elementsEqual(all.indices) {
            return Shown(items: all, hasFiles: holdsFiles)
        }
        return staying(of: found)
    }

    private func staying<Offsets: Collection<Int>>(of found: Offsets) -> Shown {
        if makesFromSearch, search == .local, !query.isEmpty, found.isEmpty { return Shown(items: [], hasFiles: false) }
        var rows = pinnedAbove
        rows.reserveCapacity(pinnedAbove.count + found.count + pinnedBelow.count)
        let isNarrowed = !query.isEmpty && (search == .local || isSearching)
        for offset in found where all[offset].pin == nil && !(isNarrowed && all[offset].isHeading) { rows.append(all[offset]) }
        rows += pinnedBelow
        return Shown(items: rows, hasFiles: holdsFiles && rows.contains { $0.file != nil })
    }

    private static func sectionStarts(of items: ArraySlice<SpotItem>) -> [String: String] {
        var starts: [String: String] = [:]
        var last: String?
        for item in items where item.section != last {
            last = item.section
            if let section = item.section { starts[item.run] = section }
        }
        return starts
    }

    private mutating func show<Offsets: Collection<Int>>(_ found: Offsets) {
        show(rows(of: found))
    }

    private mutating func show(_ rows: Shown) {
        shown = rows.items
        if let newRow, query.isEmpty { shown.insert(newRow, at: min(pinnedAbove.count, shown.count)) }
        number(rows.items)
        topCount = rows.items.isEmpty ? 0 : pinnedAbove.count
        bottomCount = rows.items.isEmpty ? 0 : pinnedBelow.count
        sectionStarts = query.isEmpty ? Self.sectionStarts(of: scrolling) : [:]
        edges = RowGroup.Edges(of: scrolling, bySection: !sectionStarts.isEmpty)
        hasFiles = rows.hasFiles
    }
}
