import SwiftUI

struct KeyedTitleLayout: Layout {
    let inset: CGFloat
    let gap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let ideal = sizes.map(\.width).reduce(0, +) + gap + inset * 2
        return CGSize(width: proposal.width ?? ideal, height: proposal.height ?? sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let title = subviews.first, let key = subviews.last else { return }
        let keySize = key.sizeThatFits(.unspecified)
        let end = bounds.maxX - inset - keySize.width - gap
        let room = max(0, end - bounds.minX - inset)
        let titleSize = title.sizeThatFits(ProposedViewSize(width: room, height: bounds.height))
        let start = max(bounds.minX + inset, min(bounds.midX - titleSize.width / 2, end - titleSize.width))
        title.place(at: CGPoint(x: start, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(titleSize))
        key.place(at: CGPoint(x: bounds.maxX - inset, y: bounds.midY), anchor: .trailing, proposal: ProposedViewSize(keySize))
    }
}
