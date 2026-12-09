import Foundation

public struct ManageGroup: Identifiable, Equatable, Sendable {
    public static let offPanel = "Off the Panel"
    public static let inSearch = "In Search"

    public let id: String
    public let title: String
    public let items: [ManageItem]
    public let count: Int?
    public var isFolded = false
    public private(set) var updatesAll = false

    public init(id: String? = nil, title: String, items: [ManageItem], isCounted: Bool = false) {
        self.id = id ?? title
        self.title = title
        self.items = items
        count = isCounted ? items.count : nil
    }

    init(updates items: [ManageItem]) {
        self.init(title: "Updates", items: items)
        updatesAll = items.contains(where: \.hasUpdate)
    }

    public var note: String? {
        title == Self.inSearch ? "These spots have no card for the panel" : nil
    }
}
