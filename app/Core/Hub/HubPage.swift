import Foundation

public enum HubPage: Hashable, Sendable {
    case overview
    case settings(SettingsPage, mark: String? = nil)
    case store(String)

    init(of item: HubListItem) {
        self = switch item.kind {
        case .page(let section): .settings(.top(section))
        case .spot: .settings(.spotOf(item.id))
        case .store: .store(item.id)
        case .setting(let found): .settings(found.page, mark: found.row.item)
        }
    }

    public var mark: String? {
        if case .settings(_, let mark) = self { mark } else { nil }
    }

    public var place: String {
        switch self {
        case .overview: "overview"
        case .settings(let page, _): page.place
        case .store(let id): id
        }
    }

    func marking(_ item: String?) -> HubPage {
        if case .settings(let page, _) = self { .settings(page, mark: item) } else { self }
    }

    func isSame(as other: HubPage) -> Bool {
        marking(nil) == other.marking(nil)
    }
}
