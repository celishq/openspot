import AppKit

/// Where the sheets lie: each whole on a screen, and a new one beside the others.
extension Desk {
    private var screens: [CGRect] { NSScreen.screens.map(\.visibleFrame) }

    func show(_ window: SheetWindow) {
        let size = window.paper.size
        let taken = windows.filter { $0 !== window && $0.isPlaced }.map(\.paper)
        let screen = NSScreen.main?.visibleFrame ?? screens.first ?? .zero
        let corner = window.state.sheet.place.map { Spread.kept($0, size: size, on: screens) } ?? Spread.place(for: size, on: screen, beside: taken)
        window.put(at: corner)
        fit(window)
        window.isPlaced = true
        window.keepPlace()
        window.orderFrontRegardless()
        // The Mac puts the caret in the first field of a window that comes up.
        window.makeFirstResponder(nil)
    }

    /// Lets a sheet grow as tall as the screen it lies on.
    func fit(_ window: SheetWindow) {
        guard let room = window.screen?.visibleFrame else { return }
        window.state.tallest = room.height - 16
    }

    func keepOnScreen(_ window: SheetWindow) {
        window.put(at: Spread.kept(window.corner, size: window.paper.size, on: screens))
        window.keepPlace()
    }
}
