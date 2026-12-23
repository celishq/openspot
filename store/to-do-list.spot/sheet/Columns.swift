import SwiftUI

/// To-dos from top to bottom, in as many columns as the height of the screen asks for, so that a long list widens its
/// sheet and never scrolls.
struct Columns: Layout {
    let width: CGFloat
    let gap: CGFloat
    let tallest: CGFloat

    /// The corner of each to-do, and the size of them all.
    static func places(of heights: [CGFloat], width: CGFloat, gap: CGFloat, tallest: CGFloat) -> (corners: [CGPoint], size: CGSize) {
        var corners: [CGPoint] = [], at = CGPoint.zero, foot: CGFloat = 0
        for height in heights {
            if at.y > 0, at.y + height > tallest { at = CGPoint(x: at.x + width + gap, y: 0) }
            corners.append(at)
            at.y += height
            foot = max(foot, at.y)
        }
        return (corners, CGSize(width: at.x + width, height: foot))
    }

    private func places(_ todos: Subviews) -> (corners: [CGPoint], size: CGSize) {
        Self.places(of: todos.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }, width: width, gap: gap, tallest: tallest)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { places(subviews).size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (todo, corner) in zip(subviews, places(subviews).corners) {
            todo.place(at: CGPoint(x: bounds.minX + corner.x, y: bounds.minY + corner.y), proposal: ProposedViewSize(width: width, height: nil))
        }
    }
}
