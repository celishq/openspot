import OpenspotCore
import SwiftUI

struct NodeLive: View {
    let node: ViewNode
    let tree: ViewTree
    var isSelected = false
    @Environment(\.spotNode) private var context
    @State private var isHovered = false
    @GestureState private var isPressed = false

    var body: some View {
        NodeFace(node: node, tree: tree, isSelected: isSelected, isHovered: isHovered, isPressed: isPressed, touch: touch)
    }

    private var touch: NodeTouch {
        NodeTouch(node: node, tree: tree, isOnCard: context.variants.contains(.card), isHovered: $isHovered, isPressed: $isPressed)
    }
}
