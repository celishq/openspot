import OpenspotCore
import SwiftUI

struct SpotArrowScroll: ViewModifier {
    let nudge: () -> SheetParts.Nudge
    let searches: Int
    var row = SpotTokens.listRow + SpotTokens.partGap
    var onEdges: (_ toTop: Bool, _ toEnd: Bool) -> Void = { _, _ in }
    @State private var position = ScrollPosition(edge: .top)
    @State private var track = ScrollTrack()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: ScrollSpan.self, of: ScrollSpan.init) { _, span in
                track.span = span
                guard !track.isNudging else { return }
                track.aim = span.offset
                report(at: span.offset)
            }
            .onChange(of: nudge()) { _, nudge in
                let span = track.span
                let aim = min(max(track.aim + CGFloat(nudge.step) * row, span.top), span.end)
                report(at: aim)
                guard aim != track.aim else { return }
                track.aim = aim
                track.isNudging = true
                withAnimation(SpotMotion.move, completionCriteria: .logicallyComplete) {
                    position.scrollTo(y: track.aim)
                } completion: {
                    track.isNudging = false
                }
            }
            .onChange(of: searches) {
                guard track.aim != track.span.top else { return }
                track.aim = track.span.top
                position.scrollTo(y: track.aim)
            }
    }

    private func report(at offset: CGFloat) {
        let span = track.span
        let edges = ScrollEdges(toTop: offset <= span.top + 0.5, toEnd: offset >= span.end - 0.5)
        guard edges != track.edges else { return }
        track.edges = edges
        onEdges(edges.toTop, edges.toEnd)
    }
}

private struct ScrollSpan: Equatable {
    var top: CGFloat = 0
    var end: CGFloat = 0
    var offset: CGFloat = 0

    init() {}

    init(_ geometry: ScrollGeometry) {
        top = -geometry.contentInsets.top
        end = max(geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height, top)
        offset = geometry.contentOffset.y
    }
}

private struct ScrollEdges: Equatable {
    let toTop: Bool
    let toEnd: Bool
}

private final class ScrollTrack {
    var span = ScrollSpan()
    var aim: CGFloat = 0
    var isNudging = false
    var edges: ScrollEdges?
}
