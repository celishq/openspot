import Foundation

public struct SetupScan: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let name: String
        public let isInUse: Bool
    }

    public let items: [Item]

    init(inUse: String?, others: [String]) {
        let rest = others.filter { $0.caseInsensitiveCompare(inUse ?? "") != .orderedSame }.map { Item(name: $0, isInUse: false) }
        items = ((inUse.map { [Item(name: $0, isInUse: true)] } ?? []) + rest).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func find(_ name: String) -> Item? {
        items.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}
