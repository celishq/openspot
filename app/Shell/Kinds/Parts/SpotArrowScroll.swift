import OpenspotCore
import SwiftUI

struct SpotArrowScroll: ViewModifier {
    let nudge: () -> SheetParts.Nudge
    let searches: Int
    var row = SpotTokens.listRow + SpotTokens.partGap
    var onEdges: (_ toTop: Bool, _ toEnd: Bool) -> Void = { _, _ in }
    @State private var position = ScrollPosition(edge: .top)
    var shared: ListScroll?
    @State private var own = ListScroll()

    private var track: ListScroll { shared ?? own }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onAppear { track.follow = { position.scrollTo(y: track.target) } }
            .onScrollGeometryChange(for: ListScroll.Span.self, of: ListScroll.Span.init) { _, span in
                track.span = span
                guard !track.isNudging else { return }
                track.aim = span.offset
                report(at: span.offset)
            }
            .onChange(of: nudge()) { _, nudge in
                let aim = track.aim(by: CGFloat(nudge.step) * row)
                report(at: aim)
                guard aim != track.aim else { return }
                track.aim = aim
                track.isNudging = true
                withAnimation(SpotMotion.move, completionCriteria: .logicallyComplete) {
                    position.scrollTo(y: track.target)
                } completion: {
                    track.isNudging = false
                }
            }
            .onChange(of: searches) {
                guard track.aim != track.span.top else { return }
                track.aim = track.span.top
                position.scrollTo(y: track.target)
            }
    }

    private func report(at offset: CGFloat) {
        let span = track.span
        let edges = ListScroll.Edges(toTop: offset <= span.top + 0.5, toEnd: offset >= span.end - 0.5)
        guard edges != track.edges else { return }
        track.edges = edges
        onEdges(edges.toTop, edges.toEnd)
    }
}
