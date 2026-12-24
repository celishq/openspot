import Foundation

public enum ViewPlace: Equatable, Sendable {
    case card
    case sample
    case preview
    case sheet(String)
    case float(String)
    case desktop
}
