import Foundation

extension SpotRun {
    public func open(need: ShowNeed = .moment, waits: Bool = false, onReady: @escaping () -> Void) {
        isParked = false
        runs.willOpen(self)
        acted()
        settle()
        list.selectFirst()
        if panel?.holdsParts != true, hasAnswer { panel = (shownAnswer?.frame).flatMap { SheetParts(output: $0, variants: runs.variants(of: spot.id)) } }
        let keepsState = scriptMode.keepsState
        let startsLaunch = spot.starts == .firstLaunch
        if !hasAnswer, keepsState || startsLaunch || (waits && list.search == .local) {
            runs.opening.holdMotion(of: spot.id, limited: !keepsState && !startsLaunch, start: onReady)
        } else {
            onReady()
        }
        show(need: need)
        if !isShowing, !hasAnswer { dropUnshownSheet() }
        followTextFiles()
        runs.updateClock()
    }

    public func forgetAnswer() {
        dropAnswer()
        dropCarried()
        pageText = nil
        panel = nil
        list = ItemList(recent: list.recent, search: list.search, prompt: list.prompt)
        list.beginLoading()
    }

    public func close() {
        guard isOpen else { return }
        sheetAgain = false
        runs.didClose(self)
        settle()
        sendMovesNow()
        sendTypedNow()
        for (key, pause) in pauses where key != Self.levelKey {
            pause.cancel()
            pauses[key] = nil
        }
        if let search = running(Self.searchKey) { stop(search) }
        editing = nil
        if menuOpening != nil { menuOpening = nil }
        runs.opening.dropMotion(of: spot.id)
        heardRows = nil
        if panel?.isSelectionMoved == true { panel?.clearSelection() }
        link.settle()
        stopUnwantedShow()
        followTextFiles()
        runs.updateClock()
    }

    func showPlace() {
        guard var next = panel else { return }
        next.show(in: runs.variants(of: spot.id))
        panel = next
    }

    public func movePart(by step: Int, toEdge: Bool = false) {
        panel?.move(by: step, toEdge: toEdge)
    }

    public func movePartLine(by lines: Int) -> Bool {
        panel?.moveLine(by: lines) ?? false
    }

    public func focusPartEdge(last: Bool) -> Bool {
        panel?.focusEdge(last: last) ?? false
    }

    public func leaveRows(upward: Bool = false) -> Bool {
        panel?.leaveRows(upward: upward) ?? false
    }

    public func focusPart(_ id: String) {
        panel?.focus(id)
    }

    func point(at item: SpotItem) {
        guard selectedPart?.isEditable != true else { return }
        if panel?.isSelectionMoved == true { panel?.clearSelection() }
        list.select(run: item.run)
    }

    public func openMenu(of part: SpotPart) {
        menuOpening = SheetParts.MenuOpening(part: part.id, serial: (menuOpening?.serial ?? 0) + 1)
    }

    public func scrollPanel(by step: Int) {
        nudge = SheetParts.Nudge(step: step, serial: nudge.serial + 1)
    }

    func floated() {
        settle()
        list.selectFirst()
        if panel?.holdsParts != true, hasAnswer { panel = (shownAnswer?.frame).flatMap { SheetParts(output: $0, variants: runs.variants(of: spot.id)) } }
        show(event: spot.kind.opensSheet ? .sheet : .panel)
        followTextFiles()
        link.settle()
        runs.updateClock()
    }

    func leftPlace(keepsAnswer: Bool = false) {
        let keepsState = scriptMode.keepsState
        if !isInView, panel?.holdsParts == true || keepsState {
            let wasOpen = isOpen
            isParked = keepsAnswer && wasOpen
            close()
            if !isParked {
                if keepsState || panel?.parts.contains(where: \.isEditable) == true {
                    panel = nil
                    expireAnswer()
                }
                if wasOpen { onReport(.closed) }
            }
        }
        followTextFiles()
        leftSight()
    }

    func leftSight() {
        stopUnwantedShow()
        link.settle()
    }

    func dropParked() {
        guard isParked else { return }
        isParked = false
        if scriptMode.keepsState || panel?.parts.contains(where: \.isEditable) == true {
            panel = nil
            expireAnswer()
        }
    }

    func panelOpened() {
        if isOpen, isShowCut {
            show(need: .change)
        } else if isOpen, panel?.holdsParts != true {
            show()
        }
        isShowCut = false
        link.settle()
    }

    func scanned(_ stamp: FileStamp?) {
        link.scanned(stamp)
    }

    func stopShows() {
        if let show = running(Self.showKey), !keepsEventRun { stop(show) }
        if let answer = running(Self.answerKey) { stop(answer) }
        link.end()
    }

    var isInView: Bool {
        isOpen && runs.isPanelOpen || isFloating
    }

    var isWanted: Bool {
        isInView || runs.wants(spot) || (!calls.isEmpty && scriptMode.keepsState)
    }

    func hears(_ event: String) -> Bool {
        isWanted || spot.triggers.reachesHidden(event)
    }

    private var keepsEventRun: Bool {
        guard let shownEvent, shownEvent.isEvent else { return false }
        return spot.triggers.reachesHidden(shownEvent.name)
    }

    func settleScript() {
        link.settle()
    }

    func stopCalls() {
        calls.forEach(stop)
    }

    func prepareToQuit() {
        pauses.values.forEach { $0.cancel() }
        pauses = [:]
        waitingFiles = []
        waitingKeys = []
        showsAgain = false
        sheetAgain = false
        moreAgain = false
        eventAgain = nil
        calls.forEach(stop)
        link.leave()
    }

    private func stopUnwantedShow() {
        guard !isWanted else { return }
        if let show = running(Self.showKey), !finishesShow, !keepsEventRun {
            stop(show)
            isShowCut = isOpen
        }
        if let search = running(Self.searchKey) { stop(search) }
    }

    func dropUnshownSheet() {
        guard runs.opening.dropMotion(of: spot.id) != nil else { return }
        runs.didClose(self)
        settle()
        runs.updateClock()
        onReport(.closed)
    }
}
