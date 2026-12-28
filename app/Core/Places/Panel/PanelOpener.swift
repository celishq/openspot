import Foundation

public enum PanelOpener: Equatable, Sendable {
    case person
    case drag
    case form(UUID)
}
