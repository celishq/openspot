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

    func close(at end: PressEnd?, ending: AfterHide? = nil) {
        guard let end, isShown, form == nil, formPane.pendingAsk == end.ask, flow.current == end.page else { return }
        formPane.pendingAsk = nil
        close(on: Press(after: .close), ending: ending) {}
    }

    func close(on press: Press, ending: AfterHide? = nil, shutsHub: Bool = false, _ send: () -> Void) {
        guard press.closes else { return send() }
        let hides = isShown && (shutsHub || !isHubOpen)
        if hides { runs.isPanelClosing = true }
        send()
        if let ending { afterHide = ending }
        if hides { host.dismiss() } else { finishClosing() }
    }
}
