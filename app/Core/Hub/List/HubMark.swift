import Foundation

public enum HubMark: Equatable, Sendable {
    case get
    case installed
    case needsYou
    case update
    case changed
    case running
}
