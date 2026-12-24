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
        let frames = layout.frames
        for id in panels.keys where frames[id] == nil { panels.removeValue(forKey: id)?.orderOut(nil) }
        for card in cards {
            guard let frame = frames[card.id] else { continue }
            if let panel = panels[card.id] {
                panel.show(card, at: frame)
            } else {
                let panel = SpotDesktopPanel(model: model, card: card, frame: frame) { [weak self] in self?.drop(card.id, at: $0, size: $1) }
                panels[card.id] = panel
                panel.orderFrontRegardless()
            }
        }
        look()
    }

    private var layout: DesktopLayout {
        DesktopLayout(screens: NSScreen.screens.compactMap(\.desktop), cards: cards)
    }

    private func drop(_ id: String, at frame: CGRect, size: SpotSize) {
        let isResized = cards.first { $0.id == id }?.size != size
        if let places = layout.moved(id, to: frame, size: size) { model.moveDesktopCards(to: places, resizing: isResized ? id : nil, to: size) }
        layOut()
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
