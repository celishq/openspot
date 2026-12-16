import OpenspotCore
import SwiftUI

struct CardTreeView: View {
    let face: ViewTree
    let size: SpotSize
    var isPressed = false
    var model: SpotsModel?
    var index = -1
    var spot: String?
    var host: (any NodeHost)?
    var pictureTimes: [String: Double] = [:]

    var body: some View {
        let follows = !face.places.isDisjoint(with: [.selected, .focus])
        let isSelected = follows && model?.selection.card == index
        let outset = SpotTokens.cardPadding(for: size, isDrawn: true)
        NodeTree(tree: face, pictureTimes: pictureTimes, outset: outset)
            .environment(\.spotSurfaceEdge, SurfaceEdge(card: size))
            .clipShape(SpotRoundShape(SurfaceEdge(card: size).outset(by: outset)))
            .environment(\.spotNode, context(isSelected: isSelected))
    }

    private func context(isSelected: Bool) -> NodeContext {
        var context = NodeContext(variants: Style.Variant.card(size).union(isPressed ? [.pressed] : []).union(isSelected ? [.selected, .focus] : []))
        context.isStill = model == nil && host == nil
        if let model, let spot { context.host = CardHost(model: model, spot: spot) }
        if let host { context.host = host }
        return context
    }
}
