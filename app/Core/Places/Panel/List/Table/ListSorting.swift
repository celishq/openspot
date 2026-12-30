public struct ListSorting: Equatable, Sendable {
    public private(set) var asked: ListSort?
    public private(set) var isWaiting = false

    public var pending: ListSort? {
        isWaiting ? asked : nil
    }

    mutating func ask(_ sort: ListSort) {
        asked = sort
        isWaiting = true
    }

    mutating func land() -> Bool {
        defer { isWaiting = false }
        return isWaiting
    }

    mutating func fail(backTo printed: ListSort?) {
        guard isWaiting else { return }
        isWaiting = false
        asked = printed.flatMap { $0.key.isEmpty ? nil : $0 }
    }
}
