import Foundation

public struct ManageChoice: Equatable, Sendable {
    public private(set) var count = 0
    public private(set) var adds = false
    public private(set) var removes = false
    public private(set) var trashes = false

    init() {}

    init(_ items: [ManageItem]) {
        count = items.count
        adds = items.contains(where: \.isOffPanel)
        removes = items.contains(where: \.isOnPanel)
        trashes = !items.isEmpty && items.allSatisfy(\.canRemove)
    }
}
