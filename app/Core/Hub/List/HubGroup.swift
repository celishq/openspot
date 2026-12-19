import Foundation

public struct HubGroup: Identifiable, Equatable, Sendable {
    public static let offPanel = "Off the Panel"
    public static let inSearch = "In Search"
    public static let inBackground = "In the Background"
    static let pages = "pages"
    static let settings = "Settings"

    public let id: String
    public let title: String
    public private(set) var items: [HubListItem]
    public private(set) var count: Int?
    public private(set) var more = 0
    public var isFolded = false
    public private(set) var updatesAll = false
    public private(set) var state: StoreState?

    public init(id: String? = nil, title: String, items: [HubListItem], isCounted: Bool = false, state: StoreState? = nil) {
        self.id = id ?? title
        self.title = title
        self.items = items
        count = isCounted ? items.count : nil
        self.state = state
    }

    init(updates items: [HubListItem]) {
        self.init(title: "Updates", items: items)
        updatesAll = items.contains(where: \.hasUpdate)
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

    var head: HubGroup {
        var head = self
        head.items = []
        return head
    }

    public var note: String? {
        title == Self.inSearch ? "These spots have no card for the panel" : nil
    }
}
