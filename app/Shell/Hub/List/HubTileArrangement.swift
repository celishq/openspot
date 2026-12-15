import OpenspotCore
import SwiftUI

struct HubTileArrangement: Layout {
    let sections: [HubGridLayout.Section]
    let words: HubGridLayout.Words
    let laid: HubLaidGrid

    struct Laid {
        var width: CGFloat?
        var grid: HubGridLayout?
    }

    func makeCache(subviews: Subviews) -> Laid {
        Laid()
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Laid) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 0
        return CGSize(width: width, height: grid(width, subviews, &cache).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Laid) {
        let grid = grid(bounds.width, subviews, &cache)
        laid.keep(grid)
        for subview in subviews {
            let frame: CGRect? = switch subview[HubTileSlot.Key.self] {
            case .board: CGRect(origin: .zero, size: bounds.size)
            case .head(let id): grid.head(of: id)
            case .stage(let id): grid.frame(of: id).map { CGRect(x: $0.minX, y: $0.minY, width: $0.width, height: SpotTokens.hubStage(width: $0.width)) }
            }
            guard let frame else {
                subview.place(at: SpotTokens.offScreen, proposal: .zero)
                continue
            }
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }

    private func grid(_ width: CGFloat, _ subviews: Subviews, _ cache: inout Laid) -> HubGridLayout {
        if cache.width == width, let grid = cache.grid { return grid }
        var heads: [String: CGFloat] = [:]
        for subview in subviews {
            if case .head(let id) = subview[HubTileSlot.Key.self] { heads[id] = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        }
        let sections = sections.map { section in
            var section = section
            section.head = heads[section.id] ?? 0
            return section
        }
        let grid = HubGridLayout(sections: sections, width: width, words: words)
        cache = Laid(width: width, grid: grid)
        return grid
    }
}
