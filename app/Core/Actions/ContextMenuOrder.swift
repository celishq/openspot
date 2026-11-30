import Foundation

public struct ContextMenuOrder: Identifiable, Equatable, Sendable {
    public let type: Subject.ContentType
    public let actions: [OrderedAction]
    public let sharedWith: Subject.ContentType?
    public let isOwn: Bool

    public var id: Subject.ContentType {
        type
    }
}
