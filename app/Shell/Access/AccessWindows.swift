import AppKit
import OpenspotCore

@MainActor
final class AccessWindows {
    private let model: SpotsModel
    private var drag: AccessDragPanel?

    init(model: SpotsModel) {
        self.model = model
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

    func showDrag(into access: MacAccess?) {
        guard access != drag?.access else { return }
        drag?.putAway()
        drag = access.map(AccessDragPanel.make)
        drag?.follow(SpotsModel.settingsApp)
    }
}
