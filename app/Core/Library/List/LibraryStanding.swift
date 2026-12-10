import Foundation

public struct LibraryStanding: Equatable, Sendable {
    public var panel = PanelMembership.none
    public var hasUpdate = false
    public var fix: String?
}
