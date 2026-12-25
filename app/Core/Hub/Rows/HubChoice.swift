import Foundation

public struct HubChoice: Equatable, Sendable {
    public private(set) var count = 0
    public private(set) var adds = false
    public private(set) var removes = false
    public private(set) var updates = false
    public private(set) var trashes = false

    init() {}

    init(_ items: [HubListItem]) {
        count = items.count
        adds = items.contains { $0.place == .offPanel }
        removes = items.contains { $0.place == .onPanel }
        updates = items.contains(where: \.hasUpdate)
        trashes = items.contains { $0.own?.canRemove == true }
    }
}
