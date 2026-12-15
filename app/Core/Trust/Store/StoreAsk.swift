import Foundation

public enum StoreAsk: Equatable, Sendable {
    case install(StoreReview)
    case clash(StoreReview)
    case update(StoreChange)
    case revert(StoreChange)
}
