import OpenspotCore
import SwiftUI

struct NodeTouch: ViewModifier {
    let node: ViewNode
    let tree: ViewTree
    let isOnCard: Bool
    @Binding var isHovered: Bool
    let isPressed: GestureState<Bool>

    func body(content: Content) -> some View {
        content
            .modifier(NodeHover(isFollowed: tree.tracksHover(node), isHovered: $isHovered))
            .modifier(NodePress(isFollowed: !isOnCard && tree.follows([.pressed], at: node), isPressed: isPressed))
            .modifier(NodeSelectable(node: node, isOnCard: isOnCard))
    }
}
