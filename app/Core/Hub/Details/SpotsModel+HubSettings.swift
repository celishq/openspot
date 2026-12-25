import Foundation

extension SpotsModel {
    func showSettings(at place: SettingsPlace) {
        asOnePress {
            guard isHubOpen else { return }
            let tab = hubTab(of: place)
            switch place {
            case .page(.top(.attention)): hub.open(picking: hub.installed.first(where: \.needsYou)?.id, in: tab)
            case .page(.top(let section)): hub.open(picking: Self.item(of: section), in: tab)
            case .page(.accessOf(let id)):
                hub.open(picking: Self.item(of: .access), in: tab)
                hub.go(to: .accessOf(id))
            case .page(.spotOf(let id)): hub.open(picking: id, in: tab)
            case .row(let item):
                guard let row = settingsBook.rows.row(item), let page = settingsBook.rows.page(of: row) else { return showSettings(at: .general) }
                showSettings(at: .page(page))
                settingsBook.point(at: row)
            case .adding(let item):
                showSettings(at: .row(item))
                if let row = settingsBook.rows.row(item) { openNewItem(of: row) }
            case .search(let words):
                hub.show(tab)
                searchHub(words)
            }
        }
    }

    func hubTab(of place: SettingsPlace) -> HubTab {
        switch place {
        case .page(.top(.attention)), .page(.spotOf): .spots
        case .row(let item), .adding(let item):
            settingsBook.rows.row(item).flatMap(settingsBook.rows.page).map { hubTab(of: .page($0)) } ?? .settings
        case .page, .search: .settings
        }
    }

    public func openSettingsPage(_ page: SettingsPage) {
        asOnePress {
            guard case .accessOf = page else { return showSettings(at: .page(page)) }
            guard isHubOpen else { return }
            hub.go(to: page)
        }
    }
}
