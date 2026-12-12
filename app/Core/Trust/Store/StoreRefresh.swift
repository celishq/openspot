import Foundation

public struct StoreRefresh: Sendable {
    public let changed: Bool
    public let failure: StoreFault?
}
