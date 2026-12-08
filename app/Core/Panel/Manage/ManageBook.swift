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
    private var lists: [ManagePlace: [ManageItem]] = [:]

    public init() {}

    public func items(of place: ManagePlace) -> [ManageItem] {
        lists[place] ?? []
    }

    public var items: [ManageItem] {
        items(of: place)
    }

    @discardableResult
    func take(_ next: [ManagePlace: [ManageItem]]) -> Bool {
        if next != lists { lists = next }
        let shown = Self.places(of: next)
        if shown != places { places = shown }
        return settle()
    }

    func open(_ next: ManagePlace, picking id: String? = nil, tab nextTab: ManageTab = .settings) {
        if next != place { place = next }
        if nextTab != tab { tab = nextTab }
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

    private static func places(of lists: [ManagePlace: [ManageItem]]) -> [ManagePlace] {
        ManagePlace.allCases.filter { place in
            place != .account && (!place.isAlert || lists[place]?.isEmpty == false)
        }
    }
}
