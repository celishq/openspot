import Foundation

public enum StoreAsk: Equatable, Identifiable, Sendable {
    case install(StoreReview)
    case clash(StoreReview)
    case update(StoreChange)
    case revert(StoreChange)

    public var id: String {
        switch self {
        case .install(let review): "install \(review.id)"
        case .clash(let review): "clash \(review.id)"
        case .update(let change): "update \(change.id)"
        case .revert(let change): "revert \(change.id)"
        }
    }
}
