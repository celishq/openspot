import Foundation

public enum ManageOffer: Equatable, Sendable {
    case get
    case update
    case allow(String)

    public var title: String {
        switch self {
        case .get: "Get"
        case .update: "Update"
        case .allow(let title): title
        }
    }
}
