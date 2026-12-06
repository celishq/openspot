import OpenspotCore
import SwiftUI

struct NodeSelectable: ViewModifier {
    let node: ViewNode
    let isOnCard: Bool
    @Environment(\.spotNode) private var context
    @Environment(\.spotSurfaceEdge) private var surface

    func body(content: Content) -> some View {
        if !isOnCard, let part = node.part, part.isSelectable, [.text, .item, .picture, .number, .series].contains(node.kind) {
            content
                .modifier(PartRing(id: part.id, host: context.host, ring: FocusRing(part: part, look: nil, surface: surface), isShown: [.text, .item, .picture].contains(node.kind)))
                .contentShape(Rectangle())
                .onTapGesture { context.host.focus(part) }
        } else {
            content
        }
    }
}
