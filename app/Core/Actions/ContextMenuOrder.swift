import Foundation

public struct ContextMenuOrder: Identifiable, Equatable, Sendable {
    public let type: Thing.ContentType
    public let actions: [OrderedAction]
    public let sharedWith: Thing.ContentType?
    public let isOwn: Bool

    public var id: Thing.ContentType {
        type
    }
}
