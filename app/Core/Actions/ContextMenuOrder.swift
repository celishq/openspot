import Foundation

public struct ContextMenuOrder: Identifiable, Equatable, Sendable {
    public let type: Thing.ContentType
    public let actions: [OrderedAction]
    public let sharedWith: Thing.ContentType?
    public let isOwn: Bool

    public var id: Thing.ContentType {
        type
    }

    public func moved(from: Int, to: Int) -> [String]? {
        let ids = actions.map(\.id)
        guard ids.indices.contains(from), ids.indices.contains(to), from != to else { return nil }
        return ActionOrder.moved(ids[from], beside: ids[to], after: from < to, in: ids)
    }
}
