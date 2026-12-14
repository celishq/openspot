import AppKit
import Observation
import OpenspotCore

@MainActor
final class DetachedWindows {
    private let model: SpotsModel
    private var floats: [String: SpotFloatPanel] = [:]
    private var appTile: AppTilePanel?

    init(model: SpotsModel) {
        self.model = model
    }

    func float(_ entry: SpotsModel.Entry, followsDrag: Bool, under item: NSRect? = nil) {
        let pointer = NSEvent.mouseLocation
        if let shown = floats[entry.id] {
            shown.item = item
            shown.show(at: pointer, isDragging: followsDrag)
            return
        }
        let window = SpotFloatPanel.make(model: model, id: entry.id, under: item)
        floats[entry.id] = window
        Task { @MainActor [model] in
            let end = ContinuousClock.now + .seconds(model.runs.opening.answerPause)
            while model.runsByID[entry.id]?.isWaiting == true, ContinuousClock.now < end {
                try? await Task.sleep(for: .milliseconds(10))
            }
            guard floats[entry.id] === window else { return }
            window.contentView?.layoutSubtreeIfNeeded()
            window.show(at: pointer, isDragging: followsDrag)
        }
    }

    func alert(_ ask: AccessGrant) {
        let alert = NSAlert()
        alert.messageText = ask.ask
        alert.informativeText = ask.message
        alert.addButton(withTitle: ask.allow)
        alert.addButton(withTitle: "Not Now")
        let answer = { [model] (response: NSApplication.ModalResponse) in
            if response == .alertFirstButtonReturn { model.nextGrantStep() } else { model.endGrant() }
        }
        guard let window = NSApp.keyWindow, window.isVisible, !(window is SpotsPanel) else { return answer(alert.runModal()) }
        alert.beginSheetModal(for: window, completionHandler: answer)
    }

    func showAppTile(for access: MacAccess) {
        appTile?.putAway()
        let tile = AppTilePanel.make(for: access)
        appTile = tile
        tile.follow(SpotsModel.settingsApp)
    }

    func hideAppTile() {
        appTile?.putAway()
        appTile = nil
    }

    func land(_ id: String) {
        floats.removeValue(forKey: id)?.orderOut(nil)
    }

    func floatTakesDrop(at point: NSPoint) -> Bool {
        floats.values.contains { $0.isVisible && $0.frame.contains(point) }
    }
}
