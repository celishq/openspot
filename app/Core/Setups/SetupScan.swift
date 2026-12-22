import Foundation

public struct SetupScan: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let name: String
        public let isInUse: Bool
    }

    private static let firstName = "Main"

    public let items: [Item]
    let nameNow: String

    init(inUse: String?, others: [String]) {
        nameNow = inUse ?? FreeName(Self.firstName).first { name in others.contains { $0.caseInsensitiveCompare(name) == .orderedSame } }
        let rest = others.filter { $0.caseInsensitiveCompare(inUse ?? "") != .orderedSame }.map { Item(name: $0, isInUse: false) }
        items = ((inUse.map { [Item(name: $0, isInUse: true)] } ?? []) + rest).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func find(_ name: String) -> Item? {
        items.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}
