import Foundation

public enum HubMark: Equatable, Sendable {
    case get
    case installed
    case needsYou(HubAttention)
    case update
    case changed
    case running

    public var title: String {
        switch self {
        case .get: "Get"
        case .installed: "Installed"
        case .needsYou(let need): need.title
        case .update: "Update"
        case .changed: "Changed since published"
        case .running: "Running"
        }
    }
}
