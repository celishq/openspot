import Foundation

public enum ManageOffer: Sendable {
    case get
    case update

    public var title: String {
        switch self {
        case .get: "Get"
        case .update: "Update"
        }
    }
}
