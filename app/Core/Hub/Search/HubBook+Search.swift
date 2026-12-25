import Foundation

extension HubBook {
    @discardableResult
    func search(_ text: String, settings index: SettingsIndex) -> Bool {
        guard search.search(text, settings: index) else { return false }
        regroup()
        search.followsFirst = search.isSearching
        if !search.isSearching { settle() }
        return true
    }

    @discardableResult
    func showAll(in group: HubGroup.Kind) -> Bool {
        guard search.isSearching, !search.showsAll(in: group), groups.contains(where: { $0.id == group && $0.more > 0 }) else { return false }
        search.showAll(in: group)
        regroup()
        return true
    }

    @discardableResult
    func followSearch() -> Bool {
        guard search.followsFirst else { return false }
        search.followsFirst = false
        let first = firstListed
        guard first != selection.picked else { return false }
        selection.pick(first)
        settle()
        return true
    }
}
