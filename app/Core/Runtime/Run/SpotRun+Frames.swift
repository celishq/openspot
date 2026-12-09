import Foundation
import os

extension SpotRun {
    static let appLog = Logger(subsystem: Bundle.main.bundleIdentifier ?? "openspot", category: "spots")

    func track(_ call: Call) {
        opened.append(call)
        guard call.made.isAct else { return }
        let started = call.made.started
        Task { [weak self, sleep = runs.clock.sleep] in
            var left = Self.actPause
            while left > 0 {
                try? await sleep(.seconds(left), .seconds(left / 10))
                guard !Task.isCancelled, let self else { return }
                left = Self.actPause - runs.clock.now().timeIntervalSince(started)
            }
            self?.showActs()
        }
    }

    func showActs() {
        let time = runs.clock.now()
        let open = opened.map(\.made).filter { $0.isAct && !$0.isStopped && !$0.hasDrawn && (time.timeIntervalSince($0.started) >= Self.actPause || says($0)) }
        let working = workers.compactMap(\.made).filter { made in made.isAct && !made.isStopped && !made.hasDrawn && !opened.contains { $0.made === made } }
        let shown = (open + working).sorted { $0.started < $1.started }
        guard !shown.elementsEqual(acts, by: ===) else { return }
        acts = shown
        runs.showActs()
    }

    func says(_ call: ScriptCall) -> Bool {
        scriptMode.keepsState && (call.status?.title != nil || call.status?.detail != nil)
    }

    func close(_ call: Call) {
        drop(call)
        showActs()
        startWaitingFiles()
        startWaitingKey()
    }

    func drop(_ call: Call) {
        call.close(in: runs.callers)
        opened.removeAll { $0 === call }
    }

    var isAsking: Bool {
        opened.contains { $0.isAsk && !$0.made.isStopped }
    }

    func drewFrame(_ call: ScriptCall) {
        guard !call.hasDrawn else { return }
        call.hasDrawn = true
        showActs()
    }

    func take(_ error: Error, of ask: Ask) {
        switch ask {
        case .show(_, let reports, _, let tells):
            answered = nil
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
        if !isParked { answered = nil }
        list.stopLoading()
    }

    func shape(of lines: Frame) -> ListShape {
        ListShape(search: Self.search(of: lines, in: spot), perLine: lines.columns, hotkeys: lines.hotkeys, opensPeek: lines.opensPeek)
    }

    static func search(of lines: Frame?, in spot: Spot) -> ItemSearch {
        spot.triggers.searchesSheet ? .script : lines?.search ?? .local
    }

    func takes(search text: String, to query: String, of call: Call, _ end: ScriptCall.End, errors: String) -> Bool {
        let lines = Frame(text: text, kinds: spot.kinds)
        guard lines.root?.value(RootKey.error.rawValue) == nil, lines.errors.isEmpty else { return false }
        call.hasAnswer = true
        if query == list.query {
            if !spot.showsState { takeHeader(lines) }
            changeList {
                $0.take(shape(of: lines))
                $0.answer(lines.items, to: query)
            }
            Task { await prepare(firstScreen(of: lines.items), []) }
        }
        finish(call, end, errors: errors)
        return true
    }

    func takeAnswer(_ lines: Frame, frame: String, to ask: Ask, keeping: String? = nil, answers: Bool = true) async {
        if case .answer(let query) = ask { return takeAnswers(lines.answers, to: query) }
        if case .show = ask, !frame.isEmpty, frame == shownFrame, lines.parts.isEmpty, panel?.holdsParts != true, !list.hasFailed { return takeRepeat(lines, answers: answers) }
        let next: ItemList.Rows? = if case .show = ask { await newRows(lines.items, search: Self.search(of: lines, in: spot)) } else { nil }
        lastAnswer = lines
        shownFrame = if case .show = ask, !frame.isEmpty, frame.utf8.count <= Self.shownFrameLimit { frame } else { nil }
        spot = spot.taking(lines)
        switch ask {
        case .show(let generation, _, let query, _):
            if answers { answered = runs.clock.now() }
            if let form = ItemForm(output: lines) { return onReport(.form(form)) }
            if spot.showsState { takeState(lines) } else { takeHeader(lines) }
            takeValue(lines)
            let kept = selecting
            selecting = nil
            let shape = shape(of: lines)
            let takeRows = {
                self.changeList {
                    $0.take(shape)
                    $0.take(prompt: lines.searchPrompt)
                    $0.take(new: self.spot.newAction)
                    if !query.isEmpty { $0.land(query) }
                    if let next { $0.replace(next) }
                    if let kept { $0.select(run: kept) }
                }
            }
            if showsSheet || panel?.holdsParts == true {
                takePanel(lines, generation: generation, keeping: keeping, rows: takeRows)
            } else {
                takeRows()
            }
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
            if !spot.showsState { takeHeader(lines) }
            changeList {
                $0.take(shape(of: lines))
                $0.answer(lines.items, to: query)
            }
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

    private static let shownFrameLimit = 256 * 1024

    private func takeRepeat(_ lines: Frame, answers: Bool) {
        if answers { answered = runs.clock.now() }
        takeValue(lines)
        let kept = selecting
        selecting = nil
        if list.isLoading || kept != nil {
            changeList {
                $0.stopLoading()
                if let kept { $0.select(run: kept) }
            }
        }
        if answers { answerArrived() }
        showAgainIfAsked()
    }

    @discardableResult
    func takePicture(_ lines: Frame, frame: String, of act: Act?) async -> Bool {
        if holdsPictures, act == nil {
            heldPicture = (lines, frame)
            return false
        }
        if act != nil { showHeld() }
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
        let header = title.map { SpotState.Header(title: $0, detail: lines.root?.value(RootKey.detail), icon: icon) }
        if header != answerHeader { answerHeader = header }
    }

    public func showHeld() {
        holdsPictures = false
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

    private func newRows(_ items: [SpotItem], search: ItemSearch) async -> ItemList.Rows {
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

    func takeState(_ lines: Frame?) {
        guard let lines, let next = try? spot.state(of: lines) else {
            if lines == nil { state = spot.headerState }
            return
        }
        state = keepingLevel(next)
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

    private func takePanel(_ lines: Frame, generation: Int?, keeping: String?, rows: () -> Void) {
        if lines.parts.isEmpty {
            rows()
            panel = SheetParts(output: lines, variants: runs.variants(of: spot.id))
        } else if let current = panel?.generation, panel?.holdsParts == true {
            rows()
            var took = false
            let bring = { took = self.panel?.take(lines, answering: generation ?? current, keeping: keeping) == true }
            if lines.tree.style.animatesLayout, panel?.tree.order != lines.tree.order { partsArrival(true, bring) } else { bring() }
            guard took else { return }
            partsAnswers += 1
            onReport(.parts)
        } else {
            partsArrival(false) {
                panel = SheetParts(output: lines, variants: runs.variants(of: spot.id))
                rows()
            }
            partsAnswers += 1
            onReport(.parts)
        }
    }
}
