import Foundation

extension SpotRuns {
    public func raise(_ event: AppSignal) {
        switch event {
        case .panel: openPanel()
        case .wake: wake()
        case .sleep: usage.flush()
        case .away: leave()
        case .back: come()
        case .clock: updateClock()
        case .query(let text): ask(text)
        case .named(let name, let value, let showsEachSpot):
            if name == EventName.frontApp { lookAtClipboard() }
            show(name, value, showsEachSpot: showsEachSpot)
        }
    }

    public func panelOpened(showsToEnd: Bool = false, over front: String? = nil, feedsAttachment: Bool = false) {
        guard !hasQuit else { return }
        openPanel(showsToEnd: showsToEnd, over: front, feedsAttachment: feedsAttachment)
    }

    func pickAttachment(_ id: String, over front: String?, ended: @escaping (ScriptCall.End) -> Void) {
        sheets[id]?.pickAttachment(over: front, ended: ended)
    }

    func stopAttach(_ id: String) {
        sheets[id]?.stopPick()
    }

    public func launched() {
        readTimers()
        for sheet in sheets.values where sheet.spot.showsAtLaunch {
            sheet.showToEnd(event: .event(EventName.appLaunch, value: nil))
        }
    }

    public func showOfferedItems() {
        for sheet in sheets.values where sheet.spot.showsOfferedItems {
            sheet.showToEnd()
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
        let watch = MacWatch(listedBy: sheets.values.map(\.spot.triggers))
        guard watch != macWatch else { return }
        macWatch = watch
        source.watch(watch)
    }

    var watchesLoad: Bool {
        loadWatch != nil
    }

    func watchLoad() {
        let isWanted = sheets.values.contains { $0.isWanted && $0.spot.triggers.events.contains(EventName.systemLoad) }
        guard let source, isWanted, !hasQuit else {
            loadWatch?.cancel()
            loadWatch = nil
            return
        }
        guard loadWatch == nil else { return }
        let first = source.measureLoad()
        let seen = now()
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
                loadSeen = (next, now())
                raise(.named(EventName.systemLoad, value: value))
            }
        }
    }

    private static let loadFreshness: TimeInterval = 10

    static let clipboardActiveSpan: TimeInterval = 30

    var clipboardWait: Duration {
        guard !isPanelOpen else { return clipboardPause }
        return (source?.idleSeconds ?? 0) < Self.clipboardActiveSpan ? clipboardPause * 2 : clipboardPause * 20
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

    func keptValue(of count: Int) -> Thing?? {
        guard let seenCopy, seenCopy.count == count, seenCopy.isRead else { return nil }
        return .some(seenCopy.value)
    }

    func keep(_ value: Thing?, of count: Int) {
        if seenCopy?.count != count { seenCopy = seen(count, at: now()) }
        seenCopy?.value = value
        seenCopy?.isRead = true
    }

    func watchClipboard(looksNow: Bool = false) {
        let isWanted = sheets.values.contains { $0.hearsEvents && $0.spot.triggers.events.contains(EventName.clipboard) }
        guard let source, isWanted, !hasQuit, !isAway else {
            clipboardWatch?.cancel()
            clipboardWatch = nil
            return
        }
        guard clipboardWatch == nil else { return }
        if !looksNow || seenCopy == nil { _ = copyAge() }
        clipboardWatch = Task { [weak self, weak source, sleep = clock.sleep] in
            var looks = looksNow
            while !Task.isCancelled {
                if !looks, let self {
                    let wait = clipboardWait
                    try? await sleep(wait, isPanelOpen ? wait / 2 : wait)
                }
                looks = false
                guard !Task.isCancelled, let self, let source else { return }
                let next = source.clipboardCount
                guard next != seenCopy?.count else { continue }
                seenCopy = seen(next, at: now())
                raise(.named(EventName.clipboard, value: nil))
            }
        }
    }

    func copyAge() -> TimeInterval? {
        guard let source else { return nil }
        let count = source.clipboardCount
        let time = now()
        if seenCopy?.count != count { seenCopy = seen(count, at: time) }
        return seenCopy.map { time.timeIntervalSince($0.at) }
    }

    func copySeen() -> SeenCopy? {
        _ = copyAge()
        return seenCopy
    }

    func keep(_ seen: SeenCopy?, over putBack: () -> Int?) {
        guard let count = putBack(), let seen else { return }
        seenCopy = SeenCopy(count: count, at: seen.at, app: seen.app, value: seen.value, isRead: seen.isRead)
    }

    func copyApp() -> FrontApp? {
        _ = copyAge()
        return seenCopy?.app
    }

    private func seen(_ count: Int, at time: Date) -> SeenCopy {
        SeenCopy(count: count, at: time, app: isPanelOpen ? nil : source?.frontApp)
    }

    func copy(before current: Thing, of spot: String, within limit: TimeInterval?) -> Thing? {
        let time = now()
        guard let age = copyAge() else { return nil }
        timelineUsed()
        return Clipboard.copy(before: current, seen: time.addingTimeInterval(-age), in: timeline, of: spot, within: limit, at: time)
    }

    func isCopy(within limit: TimeInterval) -> Bool {
        copyAge().map { $0 < limit } ?? false
    }

    func want(_ id: String) {
        guard let sheet = sheets[id], sheet.spot.triggers.events.contains(EventName.spotWant), wanted.insert(id).inserted else { return }
        sheet.show(need: .change, event: .event(EventName.spotWant, value: nil))
    }

    private func openPanel(showsToEnd: Bool = false, over front: String? = nil, feedsAttachment: Bool = false) {
        let wasOpen = isPanelOpen
        isPanelOpen = true
        if !wasOpen { wanted = [] }
        if !wasOpen { sheets.values.forEach { $0.panelOpened() } }
        if !wasOpen { lookAtClipboard() }
        updateClock()
        showPanel(toEnd: showsToEnd, over: front, feedsAttachment: feedsAttachment)
    }

    private func showPanel(toEnd: Bool = false, over front: String? = nil, feedsAttachment: Bool = false) {
        for sheet in sheets.values where sheet.spot.runsOnOpen(over: front, feedsAttachment: feedsAttachment) {
            if sheet.spot.isAttachmentSource {
                sheet.show(need: .change, event: .panel)
            } else if toEnd {
                sheet.showToEnd(event: .panel)
            } else {
                sheet.show(need: .moment, event: .panel)
            }
        }
        sheets.keys.filter(isOnGrid).forEach(want)
        sheets.values.forEach { $0.settleScript() }
    }

    private func wake() {
        let time = now()
        for sheet in sheets.values where sheet.isWanted && sheet.spot.triggers.every != nil {
            sheet.clockShown = time
            sheet.show(need: .clock, event: .clock)
        }
        sheets.values.forEach { $0.settleScript() }
        updateClock()
        scheduleTimers()
        runSchedule()
    }

    private func show(_ name: String, _ value: String?, showsEachSpot: Bool) {
        for sheet in sheets.values where (showsEachSpot || sheet.hearsEvents) && sheet.spot.triggers.admits(name, value: value) {
            sheet.show(need: showsEachSpot ? .change : .clock, event: .event(name, value: value))
        }
    }
}
