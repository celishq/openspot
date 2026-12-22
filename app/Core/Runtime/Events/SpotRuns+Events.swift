import Foundation

extension SpotRuns {
    public func raise(_ event: AppSignal) {
        switch event {
        case .panel: openPanel()
        case .wake: wake()
        case .sleep: usage.flush()
        case .sleeping: macSleeps()
        case .displays: lookAtDisplays()
        case .away: leave()
        case .back: come()
        case .clock: updateClock()
        case .query(let text): ask(text)
        case .named(let name, let value, let showsEachSpot):
            if name == EventName.frontApp { lookAtClipboard() }
            if name == EventName.accessChange { watchMacAgain() }
            if SpotEvent.named(name)?.runsAlone == true { return tell(name, value) }
            show(name, value, showsEachSpot: showsEachSpot)
        }
    }

    public func panelOpened(showsToEnd: Bool = false, over front: String? = nil, feedsAttachment: Bool = false) {
        guard !hasQuit else { return }
        openPanel(showsToEnd: showsToEnd, over: front, feedsAttachment: feedsAttachment)
    }

    func pickAttachment(_ id: String, over front: String?, ended: @escaping (ScriptCall.End) -> Void) {
        byID[id]?.pickAttachment(over: front, ended: ended)
    }

    func stopAttach(_ id: String) {
        byID[id]?.stopPick()
    }

    public func launched() {
        readTimers()
        for run in byID.values where run.spot.showsAtLaunch {
            run.showToEnd(event: .event(EventName.appLaunch, value: nil))
        }
    }

    func installed(_ id: String, keepsPanel: Bool) {
        guard let run = byID[id], run.spot.triggers.events.contains(EventName.spotInstall) else { return }
        run.trigger(ShowEvent.event(EventName.spotInstall, value: nil).message(), key: EventName.spotInstall, install: keepsPanel ? .keep : .open)
    }

    public func showOfferedItems() {
        listChange += 1
        for run in byID.values where run.spot.showsOfferedItems {
            guard isPanelOpen || run.isInView || run.lastAnswer == nil || run.shownInput?.stamp != stamps[run.spot.id] else { continue }
            run.showToEnd()
        }
    }

    func listInput(of id: String) -> ListInput {
        ListInput(change: listChange, stamp: stamps[id])
    }

    func hasStaleList(_ run: SpotRun) -> Bool {
        run.spot.showsOfferedItems && run.shownInput != listInput(of: run.spot.id)
    }

    var staleLists: [SpotRun] {
        byID.values.filter(hasStaleList)
    }

    private func showStaleLists() {
        guard !staleLists.isEmpty else { return }
        Task { [weak self] in
            guard let self, isPanelOpen else { return }
            staleLists.forEach { $0.showToEnd() }
        }
    }

    public func woke() {
        raise(.wake)
    }

    public func listen(to source: any MacEvents) {
        self.source = source
        source.listen { [weak self] in self?.raise($0) }
        macWatch = nil
        watchMac()
        watchClipboard()
        watchLoad()
    }

    func watchMac() {
        guard let source, !hasQuit else { return }
        let watch = MacWatch(listedBy: byID.values.map(\.spot.triggers))
        guard watch != macWatch else { return }
        macWatch = watch
        source.watch(watch)
        watchSleep()
    }

    private func watchMacAgain() {
        guard let source, let macWatch, !hasQuit else { return }
        source.watch(macWatch)
    }

    var watchesLoad: Bool {
        loadWatch != nil
    }

    func watchLoad() {
        let isWanted = byID.values.contains { $0.spot.triggers.events.contains(EventName.systemLoad) && $0.hears(EventName.systemLoad) }
        guard let source, isWanted, !hasQuit else {
            loadWatch?.cancel()
            loadWatch = nil
            return
        }
        guard loadWatch == nil else { return }
        let first = source.measureLoad()
        let seen = clock.now()
        let value = loadSeen.flatMap { seen.timeIntervalSince($0.at) < Self.loadFreshness ? first.value(since: $0.sample) : nil }
        loadSeen = (first, seen)
        loadWatch = Task { [weak self, weak source, sleep = clock.sleep, pause = loadPause] in
            if let value { self?.raise(.named(EventName.systemLoad, value: value)) }
            var last = first
            while !Task.isCancelled {
                try? await sleep(pause, pause / 5)
                guard !Task.isCancelled, let self, let source else { return }
                let next = source.measureLoad()
                let value = next.value(since: last)
                last = next
                loadSeen = (next, clock.now())
                raise(.named(EventName.systemLoad, value: value))
            }
        }
    }

    private static let loadFreshness: TimeInterval = 10

    static let clipboardActiveSpan: TimeInterval = 30

    var clipboardWait: Duration {
        guard !isPanelOpen else { return clipboardPause }
        return (source?.idleSeconds ?? 0) < Self.clipboardActiveSpan ? clipboardPause / 2 : clipboardPause * 20
    }

    private func leave() {
        isAway = true
        watchClipboard()
    }

    private func come() {
        isAway = false
        watchClipboard(looksNow: true)
    }

    private func lookAtClipboard() {
        guard clipboardWatch != nil else { return }
        clipboardWatch?.cancel()
        clipboardWatch = nil
        watchClipboard(looksNow: true)
    }

    var watchesClipboard: Bool {
        clipboardWatch != nil
    }

    func watchClipboard(looksNow: Bool = false) {
        let isWanted = byID.values.contains { $0.spot.triggers.events.contains(EventName.clipboard) && $0.hears(EventName.clipboard) }
        guard let source, isWanted, !hasQuit, !isAway else {
            clipboardWatch?.cancel()
            clipboardWatch = nil
            return
        }
        guard clipboardWatch == nil else { return }
        if !looksNow || copyWatch.seen == nil { copyWatch.look() }
        clipboardWatch = Task { [weak self, weak source, sleep = clock.sleep] in
            var looks = looksNow
            while !Task.isCancelled {
                if !looks, let self {
                    let wait = clipboardWait
                    try? await sleep(wait, isPanelOpen ? wait / 2 : wait)
                }
                looks = false
                guard !Task.isCancelled, let self, source != nil else { return }
                guard copyWatch.look() else { continue }
                raise(.named(EventName.clipboard, value: nil))
            }
        }
    }

    func copy(before current: Thing, of spot: String, within limit: TimeInterval?) -> Thing? {
        let time = clock.now()
        guard let age = copyWatch.age() else { return nil }
        timelineUsed()
        return Clipboard.copy(before: current, seen: time.addingTimeInterval(-age), in: timeline, of: spot, within: limit, at: time)
    }

    func want(_ id: String) {
        guard let run = byID[id], run.spot.triggers.events.contains(EventName.spotWant), wanted.insert(id).inserted else { return }
        run.show(need: .change, event: .event(EventName.spotWant, value: nil))
    }

    private func openPanel(showsToEnd: Bool = false, over front: String? = nil, feedsAttachment: Bool = false) {
        let wasOpen = isPanelOpen
        isPanelOpen = true
        if !wasOpen { wanted = [] }
        if !wasOpen { byID.values.forEach { $0.panelOpened() } }
        if !wasOpen { lookAtClipboard() }
        updateClock()
        showWindow(toEnd: showsToEnd, over: front, feedsAttachment: feedsAttachment)
    }

    private func showWindow(toEnd: Bool = false, over front: String? = nil, feedsAttachment: Bool = false) {
        for run in byID.values where run.spot.runsOnOpen(over: front, feedsAttachment: feedsAttachment) {
            if run.spot.isAttachmentSource {
                run.show(need: .change, event: .panel)
            } else if toEnd {
                run.showToEnd(event: .panel)
            } else {
                run.show(need: .moment, event: .panel)
            }
        }
        showStaleLists()
        byID.keys.filter(isOnPanel).forEach(want)
        byID.values.forEach { $0.settleScript() }
    }

    private func wake() {
        let time = clock.now()
        for run in byID.values where run.isWanted && run.spot.triggers.every != nil {
            run.clockShown = time
            run.show(need: .clock, event: .clock)
        }
        byID.values.forEach { $0.settleScript() }
        updateClock()
        scheduleTimers()
        runSchedule()
        macWoke()
    }

    private func show(_ name: String, _ value: String?, showsEachSpot: Bool) {
        for run in byID.values where run.hears(name) && run.spot.triggers.admits(name, value: value) {
            run.show(need: showsEachSpot ? .change : .clock, event: .event(name, value: value))
        }
    }
}
