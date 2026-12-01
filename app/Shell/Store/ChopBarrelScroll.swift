import AppKit
import OpenspotCore

@MainActor
final class ChopBarrelScroll {
    private var monitor: Any?
    private var pause: Task<Void, Never>?

    func start(onScroll: @escaping @MainActor (CGFloat) -> Void, onEnd: @escaping @MainActor () -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) else { return event }
            onScroll(event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * SpotTokens.chopBarrelStep)
            self?.pause?.cancel()
            self?.pause = Task { @MainActor in
                guard (try? await Task.sleep(for: .seconds(MotionTokens.chopBarrelSettle))) != nil else { return }
                onEnd()
            }
            return nil
        }
    }

    func stop() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }
}
