import Foundation

public struct StoreShelf: Equatable, Sendable {
    public let id: String
    public let name: String
    public let isBuiltIn: Bool
    public let state: StoreState
    public let spots: [String]

    public init(id: String, name: String, isBuiltIn: Bool, state: StoreState, spots: [String]) {
        self.id = id
        self.name = name
        self.isBuiltIn = isBuiltIn
        self.state = state
        self.spots = spots
    }
}
