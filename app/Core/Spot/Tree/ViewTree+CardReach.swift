import CoreGraphics

extension ViewTree {
    public func cardReach(of node: ViewNode, in variants: Set<Style.Variant>) -> CGFloat {
        guard filledRows.contains(node.id), variants.contains(.card), !variants.contains(.small) else { return 0 }
        return SpotTokens.glyphInset
    }

    static func filledRows(in nodes: [String: ViewNode]) -> Set<String> {
        Set(nodes.values.filter { box in
            box.kind == .box && !box.children.isEmpty && box.children.allSatisfy { id in
                guard let button = nodes[id], button.kind == .button, button.children.isEmpty, button.part?.press == .line else { return false }
                return SpotPart.Look.fillsCardRoom(SpotPart.Look(style: button.style.resolved(for: [.card])), grows: button.style.grows == true)
            }
        }.map(\.id))
    }
}
