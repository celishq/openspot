import Foundation

public enum SearchChange: Equatable, Sendable {
    case order([String])
    case turn(String, place: SpotPlace = .search, isOn: Bool)
    case hide(SearchRow)
    case unhide(SearchRow)
}
