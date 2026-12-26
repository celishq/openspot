import OpenspotCore
import SwiftUI

@MainActor
final class SpotListDrag {
    let row = SpotRowDrag<RowGroup.Line>()
    let scroll = ListScroll()
    private var pull: CGFloat = 0
    private var scrolled: CGFloat = 0
    private var edge: CGFloat = 0
    private var edgeScroll: Task<Void, Never>?

    func follow(_ pointer: DragGesture.Value, start: (_ y: CGFloat) -> RowDrag<RowGroup.Line>?) {
        if row.held == nil { scrolled = 0 }
        pull = pointer.translation.height
        row.follow(by: pull + scrolled) { start(pointer.startLocation.y + scroll.span.offset) }
        if row.held != nil { reach(for: pointer.location.y) }
    }

    func land(_ done: @escaping (RowMove) -> Void) {
        leaveEdge()
        row.land { if let move = $0.move { done(move) } }
    }

    private func reach(for y: CGFloat) {
        let zone = SpotTokens.listRow / 2
        edge = y < zone ? -1 : y > scroll.span.height - zone ? 1 : 0
        guard edge != 0 else { return leaveEdge() }
        guard edgeScroll == nil else { return }
        edgeScroll = Task { [weak self] in
            while !Task.isCancelled {
                self?.scrollAtEdge()
                try? await Task.sleep(for: .seconds(MotionTokens.edgeScrollPause))
            }
        }
    }

    private func leaveEdge() {
        edgeScroll?.cancel()
        edgeScroll = nil
    }

    private func scrollAtEdge() {
        let moved = scroll.move(by: edge * MotionTokens.edgeScrollStep)
        guard moved != 0 else { return }
        scrolled += moved
        row.follow(by: pull + scrolled)
    }
}
