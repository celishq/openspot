import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class SpotMenuBar: NSObject {
    private let model: SpotsModel
    private let openspotItem: OpenspotItem
    private var shown: [String: MenuBarMarkItem] = [:]

    init(model: SpotsModel, openspotItem: OpenspotItem) {
        self.model = model
        self.openspotItem = openspotItem
        super.init()
        update()
    }

    func frame(of id: String) -> NSRect? {
        shown[id]?.item.button?.window?.frame
    }

    private func update() {
        let (marks, running, open, previewed) = withObservationTracking {
            (model.menuBarMarks, model.runningSummary, model.runs.floating, model.runs.previewedMark)
        } onChange: { [weak self] in
            Task { @MainActor in self?.update() }
        }
        for id in shown.keys where !marks.contains(where: { $0.id == id }) {
            if let gone = shown.removeValue(forKey: id) { NSStatusBar.system.removeStatusItem(gone.item) }
        }
        for (id, mark) in marks {
            if let item = shown[id] { item.draw(mark, pulses: id == previewed) } else { shown[id] = makeItem(id: id, mark: mark, pulses: id == previewed) }
            shown[id]?.item.button?.highlight(open.contains(id) || id == previewed)
        }
        openspotItem.show(running: running)
    }

    private func makeItem(id: String, mark: MenuBarMark, pulses: Bool) -> MenuBarMarkItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = id
        item.button?.target = self
        item.button?.action = #selector(press)
        return MenuBarMarkItem(item: item, mark: mark, pulses: pulses)
    }

    @objc private func press(_ sender: NSStatusBarButton) {
        guard let id = shown.first(where: { $0.value.item.button === sender })?.key else { return }
        model.openFromMenuBar(id)
    }
}
