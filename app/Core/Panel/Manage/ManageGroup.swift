import Foundation

public struct ManageGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let items: [ManageItem]
    public var isFolded = false

    public init(id: String? = nil, title: String, items: [ManageItem]) {
        self.id = id ?? title
        self.title = title
        self.items = items
    }
}
