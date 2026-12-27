import Foundation

extension SpotsModel {
    public static let sessionsSpot = "openspot"
    public static let timelineSpot = "openspot/timeline"

    static let historyBinding = "history"

    func boundHistory(of spot: Spot) -> String? {
        spot.bindings.first { $0.name == Self.historyBinding }?.spot
    }

    func showHistory(of spot: Spot) {
        guard let bound = boundHistory(of: spot), entry(bound) != nil else { return showTimeline(about: spot.id) }
        present(FlowSheet(spot: bound))
    }

    public func showTimeline(about id: String?) {
        host.openTimeline(spot: id)
    }

    public func endSession() {
        sessions.park.state = .ended
        host.dismiss()
    }

    func parkPanel() {
        sessions.dropBack()
        sessions.park.hide(at: runs.clock.now())
        commitSession()
    }

    func showWindow() {
        if !isShown, sessions.park.isParked { sessions.park.state = .ended }
        host.show()
    }

    func resumePark() {
        if !sessions.window.isWalking { readSessions(older: false) }
        let kept = sessions.park
        sessions.park = Park()
        guard !kept.startsClean(at: runs.clock.now(), within: config.restoreTime) else { return startClean() }
        guard kept.isParked else { return }
        guard flow.current.map(restores) ?? true else { return startClean() }
        dropLinks()
        if let id = openSheetID, let run = runsByID[id], !run.isOpen { run.open {} }
        if !flow.pages.isEmpty { startSession() }
        if !searchText.isEmpty { textSelections += 1 }
    }

    private func startClean() {
        let walk = grant
        defer { if let walk { resume(walk) } }
        commitSession()
        form = nil
        if openSheetID != nil { closeSheet(moving: false) }
        endFlow()
        if !query.isEmpty { takeQuery("") }
    }

    public func noteRun() {
        if sessions.current == nil { startSession() }
        sessions.current?.ran = true
    }

    func noteFlow(from old: Flow) {
        guard !flow.pages.isEmpty else {
            if !old.pages.isEmpty { commitSession() }
            return
        }
        guard old.pages.isEmpty else {
            sessions.current?.place.flow = flow
            return
        }
        if let index = sessions.window.index, sessions.window.stops[index].place.flow == flow { return }
        commitSession()
        startSession()
        stopWalking()
    }

    func noteQuery() {
        guard !query.isEmpty, flow.pages.isEmpty, sessions.current?.place.start == nil else { return }
        if sessions.current == nil { startSession() } else { sessions.current?.place.query = query }
    }

    private func restores(_ page: FlowSheet) -> Bool {
        runsByID[page.spot] != nil && !runs.floating.contains(page.spot)
    }

    func startSession() {
        sessions.current = Session(place: SessionPlace(flow: flow, query: query), since: runs.clock.now())
    }

    func commitSession() {
        if let session = sessions.current, session.isWorthKeeping(at: runs.clock.now()) {
            sessions.window.add(session.place, at: runs.clock.now())
            keepInTimeline(session.place)
        }
        sessions.current = nil
    }

    private func keepInTimeline(_ place: SessionPlace) {
        let page = place.flow.current
        guard page != nil || !place.query.isEmpty else { return }
        let title = page.map { title(of: $0) } ?? place.query
        let icon = page.flatMap { runsByID[$0.spot]?.spot.picture } ?? "magnifyingglass"
        let key = page.map { "session:\($0.spot)/\($0.route ?? "")" } ?? "session:text/\(place.query)"
        var draft = Timeline.Draft(kind: .text, values: [title], title: title, icon: icon, key: key)
        draft.session = place
        let runs = runs
        let timeline = runs.timeline
        let now = runs.clock.now()
        let owner = Self.sessionsSpot
        Task.detached {
            _ = try? timeline.add(draft, of: owner, at: now)
            await runs.timelineChanged(owner, by: nil)
        }
    }

    public func openSession(_ id: String) async -> Bool {
        let timeline = runs.timeline
        guard let place = await Task.detached(operation: { timeline.entry(id)?.session }).value, place.flow.current.map(restores) ?? true else { return false }
        asOnePress {
            stopWalking()
            afterShowing({ showWindow() }) { [weak self] in self?.restore(place) }
        }
        return true
    }

    public func stepSession(by steps: Int) -> Bool {
        asOnePress {
            var moved = false
            for _ in 0..<abs(steps) {
                let step = steps < 0 ? backSession() : forwardSession()
                guard step else { break }
                moved = true
            }
            return moved
        }
    }

    func backSession() -> Bool {
        if !sessions.window.isWalking {
            let shown = SessionPlace(flow: flow, query: query)
            commitSession()
            if sessions.window.stops.first?.place.merges(with: shown) == true { _ = sessions.window.back() }
        }
        guard let stop = sessions.window.back() else {
            guard !sessions.window.isWhole else { return false }
            readSessions(older: true, thenBack: true)
            return true
        }
        restore(stop.place)
        if sessions.window.needsOlder { readSessions(older: true) }
        return true
    }

    func forwardSession() -> Bool {
        switch sessions.window.forward() {
        case nil: return false
        case .present: if openSheetID != nil { closeSheet(moving: isShown) }
        case .stop(let stop): restore(stop.place)
        }
        return true
    }

    func readSessions(older: Bool, thenBack: Bool = false) {
        guard sessions.read == .idle else {
            if thenBack { sessions.read = .reading(thenBack: true) }
            return
        }
        sessions.read = .reading(thenBack: thenBack)
        let timeline = runs.timeline
        let owner = Self.sessionsSpot
        let before = older ? sessions.window.oldest : nil
        let size = SessionWindow.size
        Task { [weak self] in
            let read = await Task.detached { timeline.sessions(of: owner, before: before, limit: size) }.value
            guard let self else { return }
            let goesBack = sessions.read == .reading(thenBack: true)
            sessions.read = .idle
            let stops = read.compactMap { entry in entry.session.map { SessionWindow.Stop(place: $0, at: entry.at) } }
            if older { sessions.window.take(older: stops, before: before, isWhole: read.count < size) } else { sessions.window.take(newest: stops, isWhole: read.count < size) }
            if goesBack, isShown, sessions.window.isWalking { _ = asOnePress { backSession() } }
        }
    }

    func stopWalking() {
        sessions.dropBack()
        sessions.window.stopWalking()
    }

    func restore(_ place: SessionPlace) {
        asOnePress {
            endFlow()
            if query != place.query { takeQuery(place.query) }
            guard let page = place.flow.current, restores(page) else {
                if openSheetID != nil { closeSheet(moving: isShown) }
                return
            }
            flow = place.flow
            show(page, moving: isShown)
        }
    }
}
