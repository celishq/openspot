import OpenspotCore
import SwiftUI

struct SpotArrowScroll: ViewModifier {
    let nudge: () -> SheetParts.Nudge
    let searches: Int
    var row = SpotTokens.listRow + SpotTokens.partGap
    var onEdges: (_ toTop: Bool, _ toEnd: Bool) -> Void = { _, _ in }
    let scroll: ListScroll
    @State private var position = ScrollPosition(edge: .top)

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onAppear { scroll.follow = { position.scrollTo(y: scroll.target) } }
            .onScrollGeometryChange(for: ListScroll.Span.self, of: ListScroll.Span.init) { _, span in
                scroll.span = span
                guard !scroll.isNudging else { return }
                scroll.aim = span.offset
                report(at: span.offset)
            }
            .onChange(of: nudge()) { _, nudge in
                let aim = scroll.aim(by: CGFloat(nudge.step) * row)
                report(at: aim)
                guard aim != scroll.aim else { return }
                scroll.aim = aim
                scroll.isNudging = true
                withAnimation(SpotMotion.move, completionCriteria: .logicallyComplete) {
                    position.scrollTo(y: scroll.target)
                } completion: {
                    scroll.isNudging = false
                }
            }
            .onChange(of: searches) {
                guard scroll.aim != scroll.span.top else { return }
                scroll.aim = scroll.span.top
                position.scrollTo(y: scroll.target)
            }
    }

    private func report(at offset: CGFloat) {
        let span = scroll.span
        let edges = ListScroll.Edges(toTop: offset <= span.top + 0.5, toEnd: offset >= span.end - 0.5)
        guard edges != scroll.edges else { return }
        scroll.edges = edges
        onEdges(edges.toTop, edges.toEnd)
    }
}
