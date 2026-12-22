import CoreGraphics

extension ViewTree {
    public func cardReach(of node: ViewNode, in variants: Set<Style.Variant>) -> CGFloat {
        guard filledRows.contains(node.id), variants.contains(.card) else { return 0 }
        let padding = Style.cardPadding(for: variants.contains(.small) ? .small : .wide)
        return (padding[.left]?.points(of: 0) ?? 0) - (padding[.top]?.points(of: 0) ?? 0)
    }

    static func filledRows(in nodes: [String: ViewNode]) -> Set<String> {
        Set(nodes.values.filter { box in
            box.kind == .box && !box.children.isEmpty && box.children.allSatisfy { id in
                nodes[id].map { $0.children.isEmpty && $0.isFilled(in: [.card]) } == true
            }
        }.map(\.id))
    }
}
