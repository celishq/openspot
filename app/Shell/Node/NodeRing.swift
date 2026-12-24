import OpenspotCore
import SwiftUI

struct NodeRing: ViewModifier {
    let node: ViewNode
    let style: Style
    let isLive: Bool
    @Environment(\.spotNode) private var context
    @Environment(\.spotSurfaceEdge) private var surface

    func body(content: Content) -> some View {
        if !context.isCard, let ring {
            content.modifier(PartRing(id: node.id, host: context.host, ring: ring, isShown: true))
        } else {
            content
        }
    }

    private var ring: FocusRing? {
        if node.kind == .button, !node.children.isEmpty {
            guard context.host.part(of: node)?.isFocusable == true else { return nil }
            return FocusRing(style: style, surface: surface) ?? FocusRing(around: surface.inner())
        }
        guard isLive, [.text, .item, .picture].contains(node.kind), let part = node.part, part.isSelectable else { return nil }
        return FocusRing(style: style, surface: surface) ?? FocusRing(part: part, look: nil, surface: surface)
    }
}
