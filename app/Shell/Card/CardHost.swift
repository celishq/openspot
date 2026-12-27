import OpenspotCore
import SwiftUI

struct CardHost: NodeHost, @MainActor Equatable {
    let model: SpotsModel
    let spot: String
    let place: ViewPlace

    static func == (one: CardHost, other: CardHost) -> Bool {
        one.model === other.model && one.spot == other.spot && one.place == other.place
    }

    func part(of node: ViewNode) -> SpotPart? {
        model.runsByID[spot]?[cardPart: node.id] ?? node.part
    }

    func set(_ part: SpotPart, to value: String) {
        model.setCardPart(spot, part.id, to: value, in: place)
    }

    func press(_ part: SpotPart) {
        model.pressCardPart(spot, part.id, in: place)
    }

    var stackPage: Int {
        model.runsByID[spot]?.stackPage ?? 0
    }

    var showsCardKeys: Bool {
        model.showsKeys(ofCard: spot)
    }

    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool {
        tree.follows([.selected], at: node) && showsCardKeys
    }
}
