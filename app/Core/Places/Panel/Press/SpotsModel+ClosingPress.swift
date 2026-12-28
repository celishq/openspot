import Foundation

extension SpotsModel {
    func close(on press: Press, closing: SheetClosing? = nil, shutsHub: Bool = false, _ send: () -> Void) {
        guard press.closes else { return send() }
        let hides = isShown && (shutsHub || !isHubOpen)
        if hides { runs.isPanelClosing = true }
        send()
        if let closing { sheetClosing = closing }
        if hides { host.dismiss() } else { finishClosing() }
    }
}
