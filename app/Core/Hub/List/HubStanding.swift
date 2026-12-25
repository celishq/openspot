import Foundation

public struct HubStanding: Equatable, Sendable {
    public var place: HubPlace?
    public var hasUpdate = false
    public var fix: String?
}
