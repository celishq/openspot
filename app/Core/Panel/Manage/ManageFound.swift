import Foundation

public struct ManageFound: Equatable, Sendable {
    public let yours: [ManageItem]
    public let store: [ManageItem]
    public let settings: [ManageItem]
    public var pinned: [ManageItem] = []

    static let none = ManageFound(yours: [], store: [], settings: [])
}
