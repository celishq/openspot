import Foundation

public struct LibraryChoice: Equatable, Sendable {
    public private(set) var count = 0
    public private(set) var adds = false
    public private(set) var removes = false
    public private(set) var updates = false
    public private(set) var trashes = false

    init() {}

    init(_ items: [LibraryListItem]) {
        count = items.count
        adds = items.contains { $0.panel == .off }
        removes = items.contains { $0.panel == .on }
        updates = items.contains(where: \.hasUpdate)
        trashes = items.contains(where: \.canRemove)
    }
}
