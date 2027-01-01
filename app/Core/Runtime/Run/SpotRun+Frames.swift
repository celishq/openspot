import Foundation
import os

extension SpotRun {
    static let appLog = Logger(subsystem: Bundle.main.bundleIdentifier ?? "openspot", category: "spots")

    func track(_ call: ScriptCall) {
        calls.append(call)
        guard call.kind != .read else { return }
        actCalls.append(call)
        Task { [weak self, sleep = runs.clock.sleep] in
            var left = Self.actPause
            while left > 0 {
                try? await sleep(.seconds(left), .seconds(left / 10))
                guard !Task.isCancelled, let self, actCalls.contains(where: { $0 === call }) else { return }
                left = Self.actPause - runs.clock.now().timeIntervalSince(call.started)
            }
            self?.showActs()
        }
    }

    func endAsks() {
        calls.forEach { $0.endAsk() }
    }

    func showActs() {
        let time = runs.clock.now()
        let shown = actCalls.filter { says($0) || $0.kind == .work && time.timeIntervalSince($0.started) >= Self.actPause }
        guard !shown.elementsEqual(acts, by: ===) else { return }
        acts = shown
        runs.showActs()
    }

    var openWork: OpenWork? {
        if isOn || actCalls.contains(where: { $0.kind == .work || says($0) }) { return OpenWork(name: spot.name) }
        return actCalls.isEmpty ? nil : OpenWork(name: spot.name, waits: true)
    }

    func says(_ call: ScriptCall) -> Bool {
        scriptMode.keepsState && (call.status?.title != nil || call.status?.detail != nil)
    }

    func callEnded(_ call: ScriptCall) {
        forget(call)
        startWaitingFiles()
        startWaitingKey()
    }

    func drewFrame(_ call: ScriptCall) {
        guard let index = actCalls.firstIndex(where: { $0 === call }) else { return }
        actCalls.remove(at: index)
        showActs()
    }

    func forget(_ call: ScriptCall) {
        calls.removeAll { $0 === call }
        endWaitToast(of: call)
        drewFrame(call)
    }

    func take(_ error: Error, of ask: Ask) {
        switch ask {
        case .show(_, let reports, _, let tells, _):
            dropHeldPage()
            expireAnswer()
            list.loadFailed()
            changeReading { $0.markStale() }
            answerArrived()
            if reports { fail(error, tells: tells) }
            if reports, spot.isAttachmentSource, let failure { onReport(.attachmentFailed(Failure(failure, error: error))) }
        case .answer(let query):
            takeAnswers([], to: query)
        case .search(let query):
            list.stopWaiting(for: query)
            answerArrived()
            if error as? SpotError != .timedOut { fail(error) }
        case .more:
            if error as? SpotError != .timedOut { fail(error) }
        }
    }

    func lost() {
        scriptEnded()
        changeReading { $0.markStale() }
        dropUnshownSheet()
    }

    func scriptEnded() {
        dropHeldPage()
        if !isParked { expireAnswer() }
        list.stopLoading()
    }

    func shape(of lines: Frame) -> ListShape {
        ListShape(search: Self.search(of: lines, in: spot), perLine: lines.columns, hotkeys: lines.hotkeys, opensPeek: lines.opensPeek, keepsRecent: lines.keepsRecent, reorderAction: lines.reorderAction, columns: lines.listColumns, picksMany: lines.picksMany, mayGoOn: spot.triggers.pages)
    }

    static func search(of lines: Frame?, in spot: Spot) -> SearchMode {
        spot.triggers.searchesSheet ? .script : lines?.search ?? .local
    }

    func takes(search text: String, to query: String, of call: OpenCall, _ end: ScriptCall.End, errors: Data) -> Bool {
        let lines = Frame(text: text, of: spot)
        guard lines.failure == nil, lines.errors.isEmpty else { return false }
        call.hasAnswer = true
        if query == list.query {
            takeTyped(lines, to: query)
            Task { await prepare(firstScreen(of: lines.items), []) }
        }
        finish(call, end, errors: errors)
        return true
    }

    func takeAnswer(_ lines: Frame, frame: String, to ask: Ask, keeping: String? = nil, answers: Bool = true) async {
        if case .answer(let query) = ask { return takeAnswers(lines.answers, to: query) }
        if case .show(_, _, _, _, let input) = ask, !frame.isEmpty, shownAnswer?.repeats(frame) == true, lines.parts.isEmpty, panel?.holdsParts != true, !list.hasFailed { return takeRepeat(lines, from: input, answers: answers) }
        let next: ItemList.Rows? = if case .show = ask { await newRows(lines.items, search: Self.search(of: lines, in: spot)) } else { nil }
        let sheets: [ReadySheet] = if case .show = ask { await ready(lines.sheets) } else { [] }
        let mark: FrameMark? = if case .show = ask, !frame.isEmpty { FrameMark(frame) } else { nil }
        shownAnswer = ShownAnswer(frame: lines, mark: mark, input: shownAnswer?.input, time: shownAnswer?.time)
        let hadRoom = !spot.shape.isEmpty
        spot = spot.taking(lines, shape: cardShape(besides: lines))
        if page.route == nil {
            let asked = lines.root?.value(SheetWidth.key).flatMap(SheetWidth.init)
            if asked != sheetWidth { sheetWidth = asked }
        }
        switch ask {
        case .show(let generation, _, let query, _, let input):
            let held = heldPage
            heldPage = nil
            if let blank = held?.state { state = blank }
            if answers { renewAnswer(from: input) }
            if let form = ItemForm(output: lines) { return onReport(.form(form)) }
            if spot.showsState { takeState(lines, leaves: spot.shape.isEmpty && (hadRoom || leavingState != nil)) } else { takeHeader(lines) }
            takeValue(lines)
            let kept = selecting
            selecting = nil
            let shape = shape(of: lines)
            let takeRows = {
                self.changeList {
                    if let held { $0 = held.rows }
                    $0.take(shape)
                    $0.take(prompt: lines.searchPrompt)
                    $0.take(new: self.spot.newAction, takesText: self.spot.makingAction != nil)
                    if !query.isEmpty { $0.land(query) }
                    if let next { $0.replace(next) }
                    for move in self.moves { $0.apply(move) }
                    if let kept, !$0.reveal(run: kept), self.selecting == nil { self.selecting = kept }
                }
            }
            if lines.isBlank, hadRoom, isOpen, !isFloating {
                isEmptied = true
            } else if showsSheet || panel?.holdsParts == true {
                takePanel(lines, generation: generation, keeping: keeping, isNewPage: held != nil, rows: takeRows)
            } else {
                takeRows()
            }
            carry(sheets)
            if list.search == .script, !list.query.isEmpty, list.query != query { self.ask() }
        case .answer:
            return
        case .more(let after, let query):
            guard query == list.query, after == list.lastRun else { return }
            changeList { $0.append(lines.items) }
            await prepare(firstScreen(of: lines.items), [])
        case .search(let query):
            await prepare(firstScreen(of: lines.items), [])
            guard query == list.query else { return }
            takeTyped(lines, to: query)
        }
        if answers { answerArrived() }
        showAgainIfAsked()
        onReport(.frame(frame))
        guard case .show = ask else { return }
        await preparePictures()
        if !lines.errors.isEmpty {
            onReport(.toast(.failure("\(spot.name) sent \(lines.errors.count) items Openspot cannot read.")))
        }
    }

    private func takeRepeat(_ lines: Frame, from input: SearchRowsInput?, answers: Bool) {
        if answers { renewAnswer(from: input) }
        takeValue(lines)
        let kept = selecting
        selecting = nil
        if list.isLoading || kept != nil || list.holdsEndedLeave {
            changeList {
                $0.stopLoading()
                $0.settleLeaves()
                if let kept, !$0.reveal(run: kept), self.selecting == nil { self.selecting = kept }
            }
        }
        if answers { answerArrived() }
        showAgainIfAsked()
    }

    @discardableResult
    func takePicture(_ lines: Frame, frame: String, of act: Act?) async -> Bool {
        if runs.isPanelClosing {
            heldPicture = (lines, frame)
            return act != nil
        }
        if let generation = act?.generation, let current = partsGeneration, generation != current {
            takeEffects(frame: frame)
            return false
        }
        await takeAnswer(lines, frame: frame, to: .show(generation: nil, reports: false, query: list.query), keeping: act?.keeping ?? editing, answers: false)
        if !spot.showsState { state = keepingLevel(state.taking(lines)) }
        return true
    }

    private func takeHeader(_ lines: Frame) {
        guard route == nil else { return }
        let title = lines.root?.value(RootKey.title)
        let icon = Icon(text: lines.root?.value(RootKey.icon))?.placed(beside: spot.url)
        let detail = lines.root?.fields.first { $0.key == RootKey.detail.rawValue }?.value
        let header = title != nil || detail == "" ? SpotState.Header(title: title, detail: detail, icon: icon) : nil
        if header != answerHeader { answerHeader = header }
    }

    func showHeld() {
        guard let held = heldPicture else { return }
        heldPicture = nil
        Task { _ = await takePicture(held.lines, frame: held.frame, of: nil) }
    }

    public func show(_ sample: SpotSample) async {
        _ = await takePicture(sample.frame, frame: sample.text, of: nil)
    }

    func takeEffects(frame: String) {
        onReport(.frame(frame))
    }

    var typedPart: String? {
        editing
    }

    private func newRows(_ items: [SpotItem], search: SearchMode) async -> ItemList.Rows {
        let list = rows
        return await Task.detached(priority: .userInitiated) { list.ready(items, search: search) }.value
    }

    private func preparePictures() async {
        let rows = list.all
        if rows != glyphs.rows { glyphs = (rows, rows.compactMap(\.glyph)) }
        await prepare(firstScreen(of: list.shown), glyphs.glyphs)
    }

    private func firstScreen(of items: [SpotItem]) -> [SpotItem] {
        Array(items.prefix(SpotTokens.firstScreen(perLine: list.perLine)))
    }

    func takeState(_ lines: Frame?, leaves: Bool = false) {
        guard let lines, let next = try? spot.state(of: lines) else {
            if lines == nil {
                leavingState = nil
                state = spot.headerState
            }
            return
        }
        guard !leaves else {
            leavingState = next
            return
        }
        leavingState = nil
        state = keepingLevel(next)
    }

    func landState() {
        guard let leaving = leavingState else { return }
        leavingState = nil
        state = keepingLevel(leaving)
    }

    private func keepingLevel(_ next: SpotState) -> SpotState {
        guard running(Self.levelKey) != nil || pauses[Self.levelKey] != nil, let level = state.level else { return next }
        return next.withLevel(level)
    }

    private func takeValue(_ lines: Frame) {
        let value = MetricValue(output: lines.hasBar ? lines.barred : lines)
        changeReading {
            $0.hasBar = lines.hasBar
            if let value { $0.take(value) } else { $0.markStale() }
        }
    }

    private func changeReading(_ change: (inout MetricReading) -> Void) {
        var next = reading
        change(&next)
        reading = next
    }

    private func changeList(_ change: (inout ItemList) -> Void) {
        var next = rows
        change(&next)
        list = next
    }

    private func takeTyped(_ lines: Frame, to query: String) {
        if !spot.showsState { takeHeader(lines) }
        let takeRows = {
            self.changeList {
                $0.take(self.shape(of: lines))
                $0.answer(lines.items, to: query)
            }
        }
        if lines.tree.isWritten { takePanel(lines, generation: nil, keeping: nil, rows: takeRows) } else { takeRows() }
    }

    private func takePanel(_ lines: Frame, generation: Int?, keeping: String?, isNewPage: Bool = false, rows: () -> Void) {
        defer { followTextFiles() }
        if lines.parts.isEmpty {
            rows()
            panel = SheetParts(output: lines, variants: runs.variants(of: spot.id))
        } else if !isNewPage, let current = panel?.generation, panel?.holdsParts == true {
            rows()
            var took = false
            let bring = { took = self.panel?.take(lines, answering: generation ?? current, keeping: keeping) == true }
            if lines.tree.style.animatesLayout, panel?.tree.order != lines.tree.order { partsArrival(true, bring) } else { bring() }
            guard took else {
                if generation != nil { showsAgain = true }
                return
            }
            partsAnswers += 1
            onReport(.parts)
        } else {
            partsArrival(false) {
                var next = SheetParts(output: lines, variants: runs.variants(of: spot.id))
                if isNewPage, let part = panel?.selected { next.focus(part) }
                panel = next
                rows()
            }
            partsAnswers += 1
            onReport(.parts)
        }
    }
}
