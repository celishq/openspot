import OpenspotCore
import SwiftUI

struct NodeTree: View {
    let tree: ViewTree
    let pictureTimes: [String: Double]
    var padding: [Style.Edge: Style.Length] = [:]
    var foot: [String] = []
    @Environment(\.spotNode) private var context
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let variants = context.variants.union([scheme == .dark ? .dark : .light])
        let style = tree.style.resolved(for: variants).padded(by: padding)
        NodeBox(children: tree.children + foot, style: style, tree: tree)
            .environment(\.spotNode.variants, variants)
            .modifier(NodeLook(style: style))
            .font(SpotType.body)
            .modifier(SpotInk())
            .environment(\.spotPictureTimes, pictureTimes)
    }
}
