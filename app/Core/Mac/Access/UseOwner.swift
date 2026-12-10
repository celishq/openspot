import Foundation

public enum UseOwner: Hashable, Sendable {
    case openspot
    case app(String)
    case browser
}
