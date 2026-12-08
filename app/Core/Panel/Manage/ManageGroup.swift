import Foundation

public struct ManageGroup: Identifiable, Equatable, Sendable {
    public let title: String
    public let items: [ManageItem]

    public var id: String {
        title
    }
}
