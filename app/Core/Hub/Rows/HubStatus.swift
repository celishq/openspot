import Foundation

public struct HubStatus: Equatable, Sendable {
    public var place: HubPlace?
    public var hasUpdate = false
    public var fix: String?

    var offer: HubOffer? {
        fix.map(HubOffer.allow) ?? (hasUpdate ? .update : nil)
    }
}
