import OpenspotCore
import SwiftUI

struct NodeSelectable: ViewModifier {
    let node: ViewNode
    let isOnCard: Bool
    @Environment(\.spotNode) private var context

    func body(content: Content) -> some View {
        if !isOnCard, let part = node.part, part.isSelectable, [.text, .item, .picture, .number, .series].contains(node.kind) {
            content
                .contentShape(Rectangle())
                .onTapGesture { context.host.focus(part) }
        } else {
            content
        }
    }
}
