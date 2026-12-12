import Foundation

public struct StoreShelf: Equatable, Sendable {
    public let id: String
    public let name: String
    public let isRelay: Bool
    public let state: StoreState
    public let spots: [String]

    public init(id: String, name: String, isRelay: Bool, state: StoreState, spots: [String]) {
        self.id = id
        self.name = name
        self.isRelay = isRelay
        self.state = state
        self.spots = spots
    }
}
