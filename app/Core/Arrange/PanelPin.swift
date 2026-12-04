import Foundation

public enum PanelPin: Equatable, Sendable {
    case pinned(PanelCell)
    case onPanel
    case full
    case unknown
}
