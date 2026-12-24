import AppKit
import OpenspotCore

@MainActor
final class DesktopWindows {
    private let model: SpotsModel
    private var cards: [DesktopCard] = []
    private var panels: [String: SpotDesktopPanel] = [:]
    private var watches: [any NSObjectProtocol] = []

    init(model: SpotsModel) {
        self.model = model
    }

    func show(_ next: [DesktopCard]) {
        cards = next
        layOut()
        watch()
    }

    func layOut() {
        let frames = NSScreen.screens.first.map { DesktopGrid(area: $0.visibleFrame).frames(of: cards) } ?? [:]
        for id in panels.keys where frames[id] == nil { panels.removeValue(forKey: id)?.orderOut(nil) }
        for card in cards {
            guard let frame = frames[card.id] else { continue }
            if let panel = panels[card.id] {
                panel.move(to: frame, size: card.size)
            } else {
                let panel = SpotDesktopPanel.make(model: model, card: card, frame: frame)
                panels[card.id] = panel
                panel.orderFrontRegardless()
            }
        }
        look()
    }

    private func look() {
        model.desktopShows(Set(panels.filter { $0.value.occlusionState.contains(.visible) }.keys))
    }

    private func watch() {
        guard !cards.isEmpty else {
            watches.forEach(NotificationCenter.default.removeObserver)
            watches = []
            return
        }
        guard watches.isEmpty else { return }
        watches = [
            NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.layOut() }
            },
            NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { [weak self] note in
                guard note.object is SpotDesktopPanel else { return }
                MainActor.assumeIsolated { self?.look() }
            },
        ]
    }
}
