import OpenspotCore
import SwiftUI

struct CardTreeView: View {
    let face: ViewTree
    let size: SpotSize
    var isPressed = false
    var model: SpotsModel?
    var index = -1
    var spot: String?
    var place = ViewPlace.card
    var host: (any NodeHost)?
    var page = 0
    var pictureTimes: [String: Double] = [:]
    var padding: [Style.Edge: Style.Length]?

    var body: some View {
        let follows = !face.places.isDisjoint(with: [.selected, .focus])
        let isSelected = follows && model?.selection.card == index
        NodeTree(tree: face, pictureTimes: pictureTimes, padding: padding ?? Style.cardPadding(for: size))
            .environment(\.spotSurfaceEdge, SurfaceEdge(card: size))
            .clipShape(SpotRoundShape(SurfaceEdge(card: size)))
            .environment(\.spotNode, context(isSelected: isSelected))
    }

    private func context(isSelected: Bool) -> NodeContext {
        var context = NodeContext(variants: Style.Variant.card(size).union(isPressed ? [.pressed] : []).union(isSelected ? [.selected, .focus] : []))
        context.isStill = model == nil && host == nil
        if context.isStill { context.host = StillCardHost(stackPage: page) }
        if let model, let spot { context.host = CardHost(model: model, spot: spot, place: place) }
        if let host { context.host = host }
        return context
    }
}
