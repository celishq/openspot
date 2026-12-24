import Foundation

extension SpotsModel {
    func close(on press: Press, picking pick: (item: SpotItem, entry: Entry)? = nil, shutsHub: Bool = false, _ send: () -> Void) {
        guard press.closes else { return send() }
        let hides = isShown && (shutsHub || !isHubOpen)
        if hides { runs.isPanelClosing = true }
        send()
        if let pick { closingPick = pick }
        if hides { host.dismiss() } else if pick != nil { finishPick() }
    }
}
