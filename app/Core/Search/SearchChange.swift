import Foundation

public enum SearchChange: Equatable, Sendable {
    case order([String])
    case turn(String, isOn: Bool)
    case items(String, isOn: Bool)
    case hide(spot: String, run: String)
    case unhide(spot: String, run: String)
}
