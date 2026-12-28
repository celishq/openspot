import Foundation

extension SpotsModel {
    struct PressEnd {
        let ask: UUID
        let page: FlowSheet?
    }

    func end(of press: Press) -> PressEnd? {
        guard press.closesWhenDone, isShown else { return nil }
        let end = PressEnd(ask: UUID(), page: flow.current)
        formPane.pendingAsk = end.ask
        return end
    }

    func close(at end: PressEnd?, closing: SheetClosing? = nil) {
        guard let end, isShown, form == nil, formPane.pendingAsk == end.ask, flow.current == end.page else { return }
        formPane.pendingAsk = nil
        close(on: Press(after: .close), closing: closing) {}
    }

    func close(on press: Press, closing: SheetClosing? = nil, shutsHub: Bool = false, _ send: () -> Void) {
        guard press.closes else { return send() }
        let hides = isShown && (shutsHub || !isHubOpen)
        if hides { runs.isPanelClosing = true }
        send()
        if let closing { sheetClosing = closing }
        if hides { host.dismiss() } else { finishClosing() }
    }
}
