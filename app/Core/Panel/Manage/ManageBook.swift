import Foundation
import Observation

@MainActor
@Observable
public final class ManageBook {
    public private(set) var place = ManagePlace.all
    public private(set) var picked: String?
    public private(set) var pickedItem: ManageItem?
    public private(set) var tab = ManageTab.settings
    public private(set) var places: [ManagePlace] = ManageBook.places(of: [:])
    public private(set) var opened: String?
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
        place.hasLayouts ? layouts[place] ?? place.firstLayout : .list
    }

    public var layout: ManageLayout {
        layout(of: place)
    }

    public var isGrid: Bool {
        !isSearching && layout == .grid
    }

    @discardableResult
    func take(_ next: [ManagePlace: [ManageItem]]) -> Bool {
        if next != lists {
            if next[.all] != lists[.all] { yours = SearchList(next[.all] ?? [], text: { Self.text(of: $0) }) }
            if next[.discover] != lists[.discover] { offered = SearchList((next[.discover] ?? []).filter { !$0.isInstalled }, text: { Self.text(of: $0) }) }
            lists = next
        }
        let shown = Self.places(of: next)
        if shown != places { places = shown }
        return settle()
    }

    func open(_ next: ManagePlace, picking id: String? = nil, tab nextTab: ManageTab = .settings) {
        if next != place { place = next }
        if nextTab != tab { tab = nextTab }
        if !query.isEmpty { query = "" }
        if found != .none { found = .none }
        let isOpened = id != nil && layout == .grid
        if (isOpened ? id : nil) != opened { opened = isOpened ? id : nil }
        let list = items(of: next)
        let chosen = next == .account ? nil : id ?? list.first?.id
        if chosen != picked { picked = chosen }
        settle()
    }

    @discardableResult
    func pick(_ id: String) -> Bool {
        guard id != picked, items.contains(where: { $0.id == id }) else { return false }
        picked = id
        if tab != .settings { tab = .settings }
        settle()
        return true
    }

    @discardableResult
    func show(_ next: ManageTab) -> Bool {
        guard next != tab, pickedItem?.isYours == true else { return false }
        tab = next
        return true
    }

    @discardableResult
    func show(_ next: ManageLayout) -> Bool {
        guard place.hasLayouts, next != layout else { return false }
        layouts[place] = next
        if opened != nil { opened = nil }
        return true
    }

    @discardableResult
    func openTile(_ id: String) -> Bool {
        guard isGrid, items.contains(where: { $0.id == id }) else { return false }
        if opened != id { opened = id }
        if picked != id { picked = id }
        if tab != .settings { tab = .settings }
        settle()
        return true
    }

    @discardableResult
    func closeTile() -> Bool {
        guard opened != nil else { return false }
        opened = nil
        return true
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
        if place != .account, !list.isEmpty, !list.contains(where: { $0.id == picked }) {
            picked = list.first?.id
            moved = true
        }
        let item = list.first { $0.id == picked }
        if item != pickedItem { pickedItem = item }
        return moved
    }

    private static func text(of item: ManageItem) -> SearchText {
        SearchText(title: item.title, subtitle: item.line)
    }

    private static func places(of lists: [ManagePlace: [ManageItem]]) -> [ManagePlace] {
        ManagePlace.allCases.filter { place in
            place != .account && (!place.isAlert || lists[place]?.isEmpty == false)
        }
    }
}
