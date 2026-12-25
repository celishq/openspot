import Foundation

public struct HubGroup: Identifiable, Equatable, Sendable {
    public let kind: Kind
    public private(set) var items: [HubListItem]
    public private(set) var count: Int?
    public private(set) var more = 0
    public var isFolded = false
    public let updatesAll: Bool
    public let state: StoreState?

    public init(_ kind: Kind, items: [HubListItem], state: StoreState? = nil) {
        self.kind = kind
        self.items = items
        self.state = state
        count = kind == .needsYou ? items.count : nil
        updatesAll = kind == .updates && items.contains(where: \.hasUpdate)
    }

    public var id: Kind {
        kind
    }

    public var title: String {
        kind.title
    }

    public var showAll: String? {
        more > 0 ? "Show All \(items.count + more)" : nil
    }

    func narrowed(to shown: [HubListItem], of total: Int) -> HubGroup {
        var group = self
        group.items = shown
        if count != nil { group.count = total }
        group.more = total - shown.count
        return group
    }
}
