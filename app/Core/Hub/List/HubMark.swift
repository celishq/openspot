import Foundation

public enum HubMark: Equatable, Sendable {
    case get
    case installed
    case needsYou(HubAttention)
    case update
    case changed
    case running
}
