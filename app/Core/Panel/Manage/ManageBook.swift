import Foundation
import Observation

@MainActor
@Observable
public final class ManageBook {
    public private(set) var place = ManagePlace.installed
    public private(set) var picked: String?
    public private(set) var pickedItem: ManageItem?
    public private(set) var marked: [String] = []
    public private(set) var chosen: Set<String> = []
    public private(set) var choice = ManageChoice()
    public private(set) var tab = ManageTab.settings
    public private(set) var places: [ManagePlace] = ManageBook.places(of: [:])
    public let light = ManageLight()
    @ObservationIgnored var hasListFocus = false
    @ObservationIgnored var menuRow: CGRect?
    @ObservationIgnored var drag: ManageDrag?
    @ObservationIgnored var dropped: (id: String, cell: PanelCell)?
    @ObservationIgnored private var anchor: String?
    @ObservationIgnored private var rows: [String: CGRect] = [:]
    @ObservationIgnored public private(set) var bounds: CGRect?
    public private(set) var opened: String?
    public private(set) var hidesInspector = false

    public var showsInspector: Bool {
        !hidesInspector && opened == nil
    }
    public private(set) var query = ""
    public private(set) var found = ManageFound.none
    private var layouts: [ManagePlace: ManageLayout] = [:]
    private var lists: [ManagePlace: [ManageItem]] = [:]
    @ObservationIgnored private var yours = SearchList<ManageItem>()
    @ObservationIgnored private var offered = SearchList<ManageItem>()

    public init() {}

    public func items(of place: ManagePlace) -> [ManageItem] {
        lists[place] ?? []
    }

    public var items: [ManageItem] {
        isSearching ? found.all : items(of: place)
    }

    public var isSearching: Bool {
        !query.isEmpty
    }

    public func layout(of place: ManagePlace) -> ManageLayout {
        layouts[place] ?? place.firstLayout
    }

    public var layout: ManageLayout {
        layout(of: place)
    }

    public var isGrid: Bool {
        !isSearching && layout == .grid
    }

    public func keep(row id: String, at rect: CGRect?) {
        rows[id] = rect
    }

    public func keep(bounds rect: CGRect) {
        bounds = rect
    }

    func row(at point: CGPoint) -> String? {
        items.first { rows[$0.id]?.contains(point) == true }?.id
    }

    func rect(ofRow id: String) -> CGRect? {
        rows[id]
    }

    @discardableResult
    func take(_ next: [ManagePlace: [ManageItem]]) -> Bool {
        if next != lists {
            if next[.installed] != lists[.installed] { yours = SearchList((next[.installed] ?? []).filter { $0.spot != nil }, text: { Self.text(of: $0) }) }
            if next[.store] != lists[.store] { offered = SearchList((next[.store] ?? []).filter { !$0.isInstalled }, text: { Self.text(of: $0) }) }
            lists = next
        }
        let shown = Self.places(of: next)
        if shown != places { places = shown }
        let listed = Set(next.values.flatMap { $0.map(\.id) })
        rows = rows.filter { listed.contains($0.key) }
        mark(marked.filter { id in items.contains { $0.id == id } })
        return settle()
    }

    func open(_ next: ManagePlace, picking id: String? = nil, tab nextTab: ManageTab = .settings) {
        if next != place { place = next }
        if nextTab != tab { tab = nextTab }
        if !query.isEmpty { query = "" }
        if found != .none { found = .none }
        let shown = nextTab == .about ? id : nil
        if shown != opened { opened = shown }
        let list = items(of: next)
        let chosen = id ?? list.first?.id
        if chosen != picked { picked = chosen }
        anchor = chosen
        mark([])
        settle()
    }

    @discardableResult
    func pick(_ id: String) -> Bool {
        guard id != picked || !marked.isEmpty, items.contains(where: { $0.id == id }) else { return false }
        anchor = id
        mark([])
        return show(id)
    }

    @discardableResult
    func toggle(_ id: String) -> Bool {
        guard items.contains(where: { $0.id == id }) else { return false }
        var next = marked.isEmpty ? picked.map { [$0] } ?? [] : marked
        anchor = id
        if let index = next.firstIndex(of: id) {
            next.remove(at: index)
            mark(next)
            return next.last.map { show($0) } ?? false
        }
        mark(next + [id])
        return show(id)
    }

    @discardableResult
    func extend(to id: String) -> Bool {
        let list = items.map(\.id)
        guard let end = list.firstIndex(of: id) else { return false }
        let start = (anchor ?? picked).flatMap { list.firstIndex(of: $0) } ?? end
        mark(Array(list[min(start, end)...max(start, end)]))
        return show(id)
    }

    @discardableResult
    func move(by step: Int) -> Bool {
        let list = items.map(\.id)
        guard !list.isEmpty else { return false }
        let index = picked.flatMap { list.firstIndex(of: $0) } ?? 0
        return pick(list[min(max(index + step, 0), list.count - 1)])
    }

    @discardableResult
    func show(_ next: ManageTab) -> Bool {
        guard next != tab, pickedItem?.isYours == true else { return false }
        tab = next
        return true
    }

    var chosenItems: [ManageItem] {
        let list = items
        guard !marked.isEmpty else { return list.filter { $0.id == picked } }
        return marked.compactMap { id in list.first { $0.id == id } }
    }

    private func show(_ id: String) -> Bool {
        guard id != picked else {
            settle()
            return false
        }
        picked = id
        if tab != .settings { tab = .settings }
        settle()
        return true
    }

    private func mark(_ next: [String]) {
        let kept = next.count > 1 ? next : []
        if kept != marked { marked = kept }
    }

    @discardableResult
    func show(_ next: ManageLayout) -> Bool {
        guard next != layout else { return false }
        layouts[place] = next
        if opened != nil { opened = nil }
        return true
    }

    @discardableResult
    func openItem(_ id: String) -> Bool {
        guard items.contains(where: { $0.id == id }) else { return false }
        if opened != id { opened = id }
        if picked != id { picked = id }
        if tab != .settings { tab = .settings }
        settle()
        return true
    }

    @discardableResult
    func closeItem() -> Bool {
        guard opened != nil else { return false }
        opened = nil
        return true
    }

    func toggleInspector() {
        hidesInspector.toggle()
    }

    @discardableResult
    func search(_ text: String, rows: [SettingRow]) -> Bool {
        guard text != query else { return false }
        query = text
        if opened != nil { opened = nil }
        let next: ManageFound
        if isSearching {
            let words = SearchQuery(text: text)
            let settings = rows.map { ManageItem(id: $0.item, kind: .row($0), title: $0.title, line: $0.name) }
            next = ManageFound(yours: yours.matching(words), store: offered.matching(words), settings: settings)
        } else {
            next = .none
        }
        if next != found { found = next }
        let first = isSearching ? found.all.first?.id : items(of: place).first?.id
        if first != picked { picked = first }
        settle()
        return true
    }

    @discardableResult
    private func settle() -> Bool {
        let list = items
        var moved = false
        if !list.isEmpty, !list.contains(where: { $0.id == picked }) {
            picked = list.first?.id
            moved = true
        }
        let item = list.first { $0.id == picked }
        if item != pickedItem { pickedItem = item }
        let nextChosen = marked.isEmpty ? Set(picked.map { [$0] } ?? []) : Set(marked)
        if nextChosen != chosen { chosen = nextChosen }
        let nextChoice = ManageChoice(chosenItems)
        if nextChoice != choice { choice = nextChoice }
        return moved
    }

    private static func text(of item: ManageItem) -> SearchText {
        SearchText(title: item.title, subtitle: item.line)
    }

    private static func places(of lists: [ManagePlace: [ManageItem]]) -> [ManagePlace] {
        ManagePlace.allCases.filter { place in
            !place.isSmart || lists[place]?.isEmpty == false
        }
    }
}
