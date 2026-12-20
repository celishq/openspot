import OpenspotCore
import SwiftUI

struct CardHost: NodeHost, @MainActor Equatable {
    let model: SpotsModel
    let spot: String

    static func == (one: CardHost, other: CardHost) -> Bool {
        one.model === other.model && one.spot == other.spot
    }

    func part(of node: ViewNode) -> SpotPart? {
        model.runsByID[spot]?[cardPart: node.id] ?? node.part
    }

    func slot(_ id: String, _ value: String?) {
        model.setCardPart(spot, id, to: value)
    }

    var stackPage: Int {
        model.runsByID[spot]?.stackPage ?? 0
    }

    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool {
        false
    }
}
