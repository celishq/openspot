import Observation
import OpenspotCore
import SwiftUI

@MainActor
@Observable
final class SpotRowDrag {
    private(set) var run: String?
    private(set) var lift: CGFloat = 0
    private var value: RowDrag?
    @ObservationIgnored let scroll = ListScroll()
    @ObservationIgnored private var pull: CGFloat = 0
    @ObservationIgnored private var scrolled: CGFloat = 0
    @ObservationIgnored private var edge: CGFloat = 0
    @ObservationIgnored private var edgeScroll: Task<Void, Never>?
    @ObservationIgnored private var isLanding = false

    var top: CGFloat {
        (value?.top ?? 0) + lift
    }

    func follow(_ pointer: DragGesture.Value, start: (_ y: CGFloat) -> RowDrag?) {
        guard !isLanding else { return }
        if value == nil {
            guard let held = start(pointer.startLocation.y + scroll.span.offset) else { return }
            value = held
            run = held.run
            scrolled = 0
        }
        pull = pointer.translation.height
        lifted()
        reach(for: pointer.location.y)
    }

    func land(_ done: @escaping (RowMove) -> Void) {
        reachNoEdge()
        guard let value, !isLanding else { return }
        isLanding = true
        withAnimation(SpotMotion.move) { lift = value.rest } completion: { [self] in
            Task { @MainActor in
                if let move = value.move { done(move) }
                self.value = nil
                run = nil
                lift = 0
                isLanding = false
            }
        }
    }

    func offset(of line: RowDrag.Line) -> CGFloat {
        value?.offset(of: line) ?? 0
    }

    private func lifted() {
        guard let next = value?.lifted(by: pull + scrolled) else { return }
        if lift != next.lift { lift = next.lift }
        if value?.place != next.place { withAnimation(SpotMotion.move) { value = next } }
    }

    private func reach(for y: CGFloat) {
        let zone = SpotTokens.listRow / 2
        edge = y < zone ? -1 : y > scroll.span.height - zone ? 1 : 0
        guard edge != 0 else { return reachNoEdge() }
        guard edgeScroll == nil else { return }
        edgeScroll = Task { [weak self] in
            while !Task.isCancelled {
                self?.scrollAtEdge()
                try? await Task.sleep(for: .seconds(MotionTokens.edgeScrollPause))
            }
        }
    }

    private func reachNoEdge() {
        edge = 0
        edgeScroll?.cancel()
        edgeScroll = nil
    }

    private func scrollAtEdge() {
        let moved = scroll.move(by: edge * MotionTokens.edgeScrollStep)
        guard moved != 0 else { return }
        scrolled += moved
        lifted()
    }
}
