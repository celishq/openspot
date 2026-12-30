import Foundation

extension SpotRun {
    public func afterAnswer(_ work: @escaping () -> Void) {
        waiter = work
        show()
    }

    public func show(selecting run: String? = nil, need: ShowNeed = .moment, event: ShowEvent? = nil, tells: Bool = true) {
        guard held == nil || held?.route != route else { return }
        let event = event ?? (need == .change ? .change : showsSheet ? .sheet : .panel)
        let wantsSheetAnswer = event == .sheet && spot.showsInSheet && shownEvent != .sheet
        if let run { selecting = run }
        if link.isAsking {
            if need == .change { showsAgain = true }
            if wantsSheetAnswer { sheetAgain = true }
            if event.isEvent { eventAgain = event }
            return
        }
        if need == .moment, !wantsSheetAnswer, !runs.hasStaleSearchRows(self), shownAnswer?.isFresh(at: runs.clock.now()) == true {
            selectKept()
            return
        }
        let query = list.search == .script && !scriptMode.keepsState ? list.query : ""
        let typed = query.isEmpty && event != .sheet ? typed ?? "" : query
        let search = typed.isEmpty ? nil : SearchQuery(text: typed)
        var message = event.message(after: pageInputs, search: search)
        if event == .sheet, message.handler == ScriptEntry.show.name, let opened = page.query, !opened.isEmpty {
            message.inputs.append(.init(key: Self.queryInput, value: opened))
        }
        let isSent = send(Call(
            message: message,
            key: Self.showKey,
            limit: runs.showLimit,
            event: event,
            purpose: .ask(.show(generation: partsGeneration ?? SheetParts.firstGeneration, reports: need != .clock, query: query, tells: tells && event != .panel, input: runs.searchRowsInput(of: spot.id)))
        ))
        self.typed = nil
        if isSent {
            shownEvent = event
            if !list.holdsItems || list.hasFailed { list.beginLoading() }
        }
    }

    public func search(_ text: String) {
        if panel?.isSelectionMoved == true { panel?.clearSelection() }
        if list.search == .local { return find(text) }
        let answersAtOnce = spot.mode == .inline || scriptMode.keepsState
        guard list.search(text, narrows: !answersAtOnce), list.search == .script else { return }
        if let older = running(Self.searchKey) { stop(older) }
        moreAgain = false
        if answersAtOnce { return ask() }
        after(Self.textPause, key: Self.searchKey) { [weak self] in self?.ask() }
    }

    public func take(query text: String) {
        list.search(text, narrows: false)
        expireAnswer()
    }

    private func find(_ text: String) {
        var next = list
        guard next.beginFinding(text) else { return }
        next.take(next.found())
        list = next
    }

    public func more() {
        guard spot.triggers.pages, !list.isWhole, !list.isWaiting, !list.sorting.isWaiting, let last = list.lastRun else { return }
        guard !link.isAsking, running(Self.moreKey) == nil else {
            moreAgain = true
            return
        }
        moreAgain = false
        let query = list.query
        send(Call(
            message: ScriptEntry.sheetMore.message([last], query.isEmpty ? [] : [query], after: pageInputs),
            key: Self.moreKey,
            limit: runs.showLimit,
            event: .event(EventName.sheetMore, value: nil),
            purpose: .ask(.more(after: last, query: query))
        ))
    }

    public func sort(by key: String) {
        guard list.sort(by: key) else { return }
        if let older = running(Self.moreKey) { stop(older) }
        moreAgain = false
        if list.search == .script, !list.query.isEmpty { ask() } else { show(need: .change, event: .sheet) }
    }

    func ask() {
        let query = list.query
        if let older = running(Self.searchKey) { stop(older) }
        pauses[Self.searchKey]?.cancel()
        pauses[Self.searchKey] = nil
        let event = ShowEvent.typed(query, inSheet: true)
        send(Call(
            message: event.message(after: pageInputs, search: SearchQuery(text: query)),
            key: Self.searchKey,
            limit: runs.showLimit,
            event: event,
            purpose: .ask(.search(query))
        ))
    }

    public func answer(_ text: String) {
        guard text != answerQuery else { return }
        answerQuery = text
        askAnswer()
    }

    func askAnswer() {
        let text = answerQuery
        if let older = running(Self.answerKey) { stop(older) }
        pauses[Self.answerKey]?.cancel()
        pauses[Self.answerKey] = nil
        guard !text.isEmpty else {
            answeredQuery = ""
            answerWaiters = []
            takeAnswers([])
            return
        }
        guard spot.mode == .inline || scriptMode.keepsState else { return after(Self.answerPause, key: Self.answerKey) { [weak self] in self?.sendAnswer(text) } }
        sendAnswer(text)
    }

    private func sendAnswer(_ text: String) {
        let event = ShowEvent.typed(text, inSheet: false)
        send(Call(
            message: event.message(search: runs.search(of: text)),
            key: Self.answerKey,
            limit: runs.showLimit,
            event: event,
            purpose: .ask(.answer(text))
        ))
    }

    public func afterAnswers(_ work: @escaping () -> Void) {
        if isAnswering { answerWaiters.append(work) } else { work() }
    }

    func takeAnswers(_ rows: [SpotItem], to query: String? = nil, isStopped: Bool = false) {
        if isStopped, rows.isEmpty, query == answeredQuery { return }
        if let query {
            guard query == answerQuery else { return }
            answeredQuery = query
        }
        if rows != answers {
            answers = rows
            onReport(.listChange)
        }
        guard !isAnswering else { return }
        if query != nil { onReport(.answered) }
        let waiting = answerWaiters
        answerWaiters = []
        waiting.forEach { $0() }
    }

    var isShowing: Bool {
        link.isAsking
    }

    private func selectKept() {
        guard let run = selecting else { return }
        selecting = nil
        list.reveal(run: run)
    }

    func showToEnd(event: ShowEvent? = nil) {
        finishesShow = true
        show(need: .change, event: event)
    }

    func answerArrived() {
        hasAsked = true
        finishesShow = false
        let work = waiter
        waiter = nil
        work?()
        runs.opening.startMotion(of: spot.id)
    }

    func showAgainIfAsked() {
        defer { if moreAgain { more() } }
        guard !link.isAsking else { return }
        if sheetAgain {
            sheetAgain = false
            showsAgain = false
            show(need: .change, event: .sheet)
            guard !link.isAsking else { return }
        }
        guard showsAgain || eventAgain != nil else { return }
        let need: ShowNeed = showsAgain ? .change : .clock
        let event = eventAgain
        showsAgain = false
        eventAgain = nil
        show(need: need, event: event)
    }

    func take(held frame: Frame) async {
        await takeAnswer(frame, frame: "", to: .show(generation: nil, reports: false, query: ""))
    }

    func take(subject inputs: [TextBlock.Field]?) {
        guard inputs != nil || subject != nil else { return }
        subject = inputs
        subjectPipe = nil
        expireAnswer()
        shownEvent = nil
        shownAnswer?.mark = nil
    }

    func showOnce() {
        guard spot.hasSheet else { return }
        show(need: .change, event: spot.triggers.searchesSheet && !list.query.isEmpty ? .sheet : nil)
    }
}
