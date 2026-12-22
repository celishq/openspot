import Foundation

public enum HubMark: Equatable, Sendable {
    case get
    case installed
    case needsYou(HubAttention)
    case update
    case changed
    case running
    case off

    public var title: String {
        switch self {
        case .get: "Get"
        case .installed: "Installed"
        case .needsYou(let need): need.title
        case .update: "Update"
        case .changed: "Changed since published"
        case .running: "Running"
        case .off: "Off"
        }
    }

    public var symbol: String? {
        switch self {
        case .update: "arrow.down.circle"
        case .changed: "arrow.up.circle"
        case .installed: "checkmark"
        case .get, .needsYou, .running, .off: nil
        }
    }
}
