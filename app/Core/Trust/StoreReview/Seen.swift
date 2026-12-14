import Foundation

struct Seen<Item: Hashable & Codable & Sendable>: Codable, Equatable, Sendable {
    private(set) var items: Set<Item>?

    mutating func take(_ next: Set<Item>) -> Set<Item> {
        defer { items = next }
        return items.map { next.subtracting($0) } ?? []
    }
}
