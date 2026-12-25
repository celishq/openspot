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

    func showAll(in group: HubGroup.Kind) {
        guard search.isSearching, !search.showsAll(in: group), groups.contains(where: { $0.id == group && $0.more > 0 }) else { return }
        search.showAll(in: group)
        regroup()
    }

    func followSearch() {
        guard search.followsFirst else { return }
        search.followsFirst = false
        let first = firstListed
        guard first != selection.picked else { return }
        selection.pick(first)
        settle()
    }
}
