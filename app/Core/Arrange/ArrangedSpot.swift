import Foundation

public struct ArrangedSpot: Equatable, Sendable {
    public let id: String
    public let name: String
    public let icon: String
    public let isOnPanel: Bool

    public init(id: String, name: String, icon: String, isOnPanel: Bool) {
        self.id = id
        self.name = name
        self.icon = icon
        self.isOnPanel = isOnPanel
    }
}
