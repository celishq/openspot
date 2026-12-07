import Foundation

public struct StoreGroup: Identifiable, Equatable, Sendable {
    public let title: String?
    public let cards: [StoreCard]

    public var id: String {
        title ?? ""
    }

    static func of(_ cards: [StoreCard], at place: StorePlace) -> [StoreGroup] {
        guard place == .mine else { return cards.isEmpty ? [] : [StoreGroup(title: nil, cards: cards)] }
        let groups = [
            StoreGroup(title: "Updates", cards: cards.filter { $0.mark == .update }),
            StoreGroup(title: "Installed", cards: cards.filter { $0.mark != .update })
        ].filter { !$0.cards.isEmpty }
        return groups.count > 1 ? groups : groups.map { StoreGroup(title: nil, cards: $0.cards) }
    }
}
