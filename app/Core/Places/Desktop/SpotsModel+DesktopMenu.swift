import Foundation

extension SpotsModel {
    public func desktopMenu(of id: String) -> [[ActionMenu.Row]] {
        guard let entry = card(id: id), let rows = actionMenu(on: Target(entry: entry, item: nil, in: .float))?.rows else { return [] }
        let shown = rows.filter { row in
            guard let action = row.action else { return true }
            return ![.hide, .alias, .open, .history].contains(action.kind)
        }
        return shown.reduce(into: []) { groups, row in
            if groups.last?.last?.section == row.section { groups[groups.count - 1].append(row) } else { groups.append([row]) }
        }
    }

    public func pressDesktopMenu(_ row: ActionMenu.Row, of id: String) {
        asOnePress {
            guard let entry = card(id: id) else { return }
            guard let action = row.action else { return pressDesktopCard(id) }
            let target = Target(entry: entry, item: nil, in: .float)
            if let owner = row.owner { return run(action, offeredBy: owner, on: target) }
            if let own = action.ownID, isLocked(own, of: entry.spot.id) { return grant(entry, for: own) }
            run(action, on: target)
        }
    }
}
