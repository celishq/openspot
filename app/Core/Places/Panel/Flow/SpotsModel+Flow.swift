import Foundation

extension SpotsModel {
    @discardableResult
    public func open(_ id: String) -> Bool {
        open(FlowSheet(spot: id))
    }

    @discardableResult
    public func open(_ page: FlowSheet) -> Bool {
        guard entry(page.spot) != nil else { return false }
        afterShowing({ showWindow() }) { [weak self] in
            guard let self else { return }
            endFlow()
            push(page)
        }
        return true
    }

    @discardableResult
    public func present(_ page: FlowSheet, from caller: String? = nil, replace: Bool = false) -> Bool {
        guard isShown, openSheetID != nil else {
            let row = isShown ? selectedEntry.flatMap { $0.spot.id == caller ? $0.id : nil } : nil
            return open(FlowSheet(spot: page.spot, route: page.route, title: page.title, source: row, query: page.query))
        }
        return push(page, replace: replace)
    }

    @discardableResult
    public func push(_ sheet: FlowSheet, replace: Bool = false) -> Bool {
        guard entry(sheet.spot)?.spot != nil else { return false }
        if let route = sheet.route, !opensSheet(sheet.spot) {
            runsByID[sheet.spot]?.pick(SpotItem(title: sheet.title ?? route, run: route))
            return true
        }
        let moves = isShown
        if !moves { showWindow() }
        bringPanel()
        guard let route = sheet.route else {
            pushFirst(sheet.spot, moving: moves, title: sheet.title, source: sheet.source, query: sheet.query)
            return true
        }
        if openSheetID == nil {
            endFlow()
            if hasPages, selectedCardRun?.spot.id == sheet.spot { flow.push(FlowSheet(spot: sheet.spot)) }
        }
        let next = FlowSheet(spot: sheet.spot, route: route, title: sheet.title ?? runsByID[sheet.spot]?.list.all.first { $0.run == route }?.title, query: sheet.query)
        if replace, flow.current != nil { flow.replaceCurrent(with: next.kept) } else { flow.push(next.kept) }
        show(next, moving: moves, inPlace: replace)
        return true
    }

    @discardableResult
    public func pop(in id: String, all: Bool = false) -> Bool {
        guard openSheetID == id, flow.current?.spot == id else { return false }
        guard all else { return flow.behind != nil && popPage() }
        var start = flow.index
        while start > 0, flow.pages[start].route != nil, flow.pages[start - 1].spot == id { start -= 1 }
        return start < flow.index && popPage(steps: flow.index - start)
    }

    @discardableResult
    public func leave(_ id: String) -> Bool {
        guard openSheetID == id, flow.current?.spot == id else { return false }
        close(in: id)
        return true
    }

    private func close(in id: String) {
        guard flow.current?.spot == id else { return }
        var start = flow.index
        while start > 0, flow.pages[start].route != nil, flow.pages[start - 1].spot == id { start -= 1 }
        if start == 0 { closeSheet(moving: isShown) } else { popPage(steps: flow.index - start + 1) }
    }

    @discardableResult
    public func popPage(steps: Int = 1) -> Bool {
        guard openSheetID != nil, let page = flow.pop(steps: steps) else { return false }
        show(page, moving: isShown)
        return true
    }

    @discardableResult
    public func back(steps: Int = 1) -> Bool {
        asOnePress {
            guard openSheetID != nil, let page = flow.back(steps: steps) else { return false }
            show(page, moving: isShown)
            return true
        }
    }

    @discardableResult
    public func forward(steps: Int = 1) -> Bool {
        asOnePress {
            guard openSheetID != nil, let page = flow.forward(steps: steps) else { return false }
            show(page, moving: isShown)
            return true
        }
    }

    public func swipe(by step: Int) -> Bool {
        asOnePress {
            guard mode == .sheet || mode == .panel else { return false }
            return turnPage(by: step) || (step < 0 ? back() : forward())
        }
    }

    func move(_ move: FlowMove, in id: String) {
        let isPush = if case .push = move { true } else { false }
        let isClose = move == .close && flow.current?.spot == id
        guard openSheetID == id || openSheetID == nil && (isPush || isClose) else { return }
        switch move {
        case .pop(true): pop(in: id, all: true)
        case .pop(false) where flow.behind == nil && flow.current?.spot == id: closeSheet(moving: isShown)
        case .pop: pop(in: id)
        case .close: close(in: id)
        case .push(let spot, let page, let title, let replace, let query): push(FlowSheet(spot: spot ?? id, route: page, title: title, query: query), replace: replace)
        case .session(let session): Task { await openSession(session) }
        case .query(let text): openSheet?.search(text)
        }
    }

    func opensSheet(_ id: String) -> Bool {
        entry(id)?.kind.opensSheet == true
    }

    func handleStepKey(_ key: ActionKey) -> Bool? {
        let inSheet = openSheetID != nil
        switch FlowKey(key) {
        case .back:
            guard inSheet else { return nil }
            _ = back()
            return true
        case .forward:
            guard inSheet else { return nil }
            _ = forward()
            return true
        case .previousSession: return stepSession(by: -1) || inSheet
        case .nextSession: return stepSession(by: 1) || inSheet
        case .panel:
            guard inSheet else { return nil }
            closeSheet(moving: isShown)
            return true
        case nil: return nil
        }
    }

    func show(_ page: FlowSheet, moving: Bool, inPlace: Bool = false) {
        let leavesForm = form?.page.map { $0 != page } == true
        let steps = moving && !inPlace && !isStepping && openSheetID == page.spot && runsByID[page.spot].map { $0.route != page.route } == true
        if leavesForm, !steps { form = nil }
        guard !(moving && isStepping) else { return }
        guard let run = runsByID[page.spot] else {
            flow.remove(spot: page.spot)
            if let current = flow.current { show(current, moving: moving) } else { closeSheet(moving: moving) }
            return
        }
        guard openSheetID == page.spot else {
            run.show(page)
            waitPush(moving: moving)
            return present(page.spot, moving: moving)
        }
        if run.route != page.route { closeMenu() }
        guard moving, !inPlace, run.route != page.route else {
            run.show(page, inPlace: inPlace)
            return showEdges()
        }
        pushIn {
            if leavesForm { form = nil }
            return run.show(page) ? nil : run
        }
    }

    func dropLinks() {
        for spot in Set(flow.pages.map(\.spot)) { runsByID[spot]?.dropLink() }
    }

    func endFlow() {
        for page in flow.pages where page.route != nil { runsByID[page.spot]?.show(FlowSheet(spot: page.spot)) }
        dropLinks()
        flow.clear()
        showEdges()
    }

    func title(of sheet: FlowSheet) -> String {
        sheet.title ?? (sheet.route == nil ? entry(sheet.spot)?.spot.name : nil) ?? sheet.route ?? sheet.spot
    }
}
