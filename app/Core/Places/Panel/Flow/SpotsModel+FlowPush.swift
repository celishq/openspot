import Foundation

extension SpotsModel {
    func pushIn(_ swap: () -> SpotRun?) {
        step(swap)
    }

    func waitPush(moving: Bool) {
        flowStep.waitsForPush = moving
        if !moving { showEdges() }
    }

    func takeWaitingPush(_ swap: () -> Void) -> Bool {
        guard flowStep.waitsForPush else { return false }
        flowStep.waitsForPush = false
        step {
            swap()
            return nil
        }
        return true
    }

    func dropWaitingPush() {
        guard flowStep.waitsForPush else { return }
        flowStep.waitsForPush = false
        showEdges()
        showQueued()
    }

    var isStepping: Bool {
        flowStep.waitsForPush || (flowEdges.from != nil && !flowStep.hasLanded)
    }

    func showEdges() {
        flowStep.start()
        let next = FlowEdges(flow: flow, title: title(of:))
        if next != flowEdges { flowEdges = next }
    }

    private func step(_ swap: () -> SpotRun?) {
        var loading: SpotRun?
        let target = flow
        snap {
            standEdges()
            loading = swap()
        }
        let step = flowStep.number
        let move: () -> Void = { [weak self] in
            guard let self else { return }
            host.nextFrame { [weak self] in
                guard let self, step == flowStep.number else { return }
                host.change(.grow(isOpen: true), { moveEdges(to: target) }, completion: { [weak self] in self?.land(step) }, removal: { [weak self] in self?.settleEdges(step) })
            }
        }
        if let loading { loading.holdPageMotion(start: move) } else { move() }
    }

    private func land(_ step: Int) {
        guard step == flowStep.number else { return }
        flowStep.land()
        showQueued()
    }

    private func settleEdges(_ step: Int) {
        guard step == flowStep.number else { return }
        if flowEdges.settled != flowEdges { snap { flowEdges = flowEdges.settled } }
        showQueued()
    }

    private func showQueued() {
        guard let current = flow.current, current != flowEdges.shown, openSheetID != nil else { return }
        show(current, moving: isShown)
    }

    private func standEdges() {
        flowStep.start()
        guard flowEdges.shown != nil, let open = openSheetID, let run = runsByID[open], let rect = shownSheetRect else { return }
        let page = formPane.rect == nil ? SheetPage(run: run, rect: rect, query: searchText, recording: recording, keyStatus: keys.status) : nil
        flowEdges = flowEdges.standing(at: rect, holding: page, in: flow, title: title(of:))
    }

    private func moveEdges(to target: Flow) {
        flowEdges = flowEdges.moved(to: FlowEdges(flow: target, title: title(of:)))
    }

    private var shownSheetRect: CGRect? {
        formPane.rect ?? openSheetID.flatMap { runsByID[$0]?.sheetRect }
    }
}
