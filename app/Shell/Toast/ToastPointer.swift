import AppKit
import OpenspotCore

@MainActor
final class ToastPointer {
    private static let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]

    private weak var window: (any ClickWindow)?
    private let area: @MainActor () -> CGRect
    private let onCross: @MainActor (Bool) -> Void
    private var monitors: [Any] = []

    init(window: any ClickWindow, area: @escaping @MainActor () -> CGRect, onCross: @escaping @MainActor (Bool) -> Void = { _ in }) {
        self.window = window
        self.area = area
        self.onCross = onCross
    }

    func start() {
        check()
        guard monitors.isEmpty else { return }
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: Self.moves) { [weak self] _ in
                MainActor.assumeIsolated { self?.check() }
            },
            NSEvent.addLocalMonitorForEvents(matching: Self.moves) { [weak self] event in
                self?.check()
                return event
            }
        ].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        take(false)
    }

    func check() {
        take(area().contains(NSEvent.mouseLocation))
    }

    private func take(_ isInside: Bool) {
        if window?.takeClicks(isInside) == true { onCross(isInside) }
    }
}
