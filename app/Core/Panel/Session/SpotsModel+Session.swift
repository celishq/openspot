import Foundation

extension SpotsModel {
    public static let sessionsSpot = "openspot"
    public static let timelineSpot = "openspot/timeline"

    static let historyBinding = "history"

    enum SessionRead: Equatable { case idle, reading(thenBack: Bool) }

    func boundHistory(of spot: Spot) -> String? {
        spot.bindings.first { $0.name == Self.historyBinding }?.spot
    }

    func showHistory(of spot: Spot) {
        guard let bound = boundHistory(of: spot), entry(bound) != nil else { return showTimeline(about: spot.id) }
        present(FlowSheet(spot: bound))
    }

    func showTimeline(about id: String, tag: String? = nil) {
        present(FlowSheet(spot: Self.timelineSpot, query: "spot:\(id) " + (tag.map { "tag:\($0) " } ?? "")))
    }

    public func endSession() {
        park.state = .ended
        host.dismiss()
    }

    func parkPanel() {
        if sessionRead == .reading(thenBack: true) { sessionRead = .reading(thenBack: false) }
        park.hide(at: runs.clock.now())
        commitSession()
    }

    func showWindow() {
        if !isShown, park.isParked { park.state = .ended }
        host.show()
    }

    func resumePark() {
        if !window.isWalking { readSessions(older: false) }
        let kept = park
        park = Park()
        guard !kept.startsClean(at: runs.clock.now(), within: config.restoreTime) else { return startClean() }
        guard kept.isParked else { return }
        guard flow.current.map(restores) ?? true else { return startClean() }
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
        if session == nil { startSession() }
        session?.ran = true
    }

    func noteFlow(from old: Flow) {
        guard !flow.pages.isEmpty else {
            if !old.pages.isEmpty { commitSession() }
            return
        }
        guard old.pages.isEmpty else {
            session?.place.flow = flow
            return
        }
        if let index = window.index, window.stops[index].place.flow == flow { return }
        commitSession()
        startSession()
        stopWalking()
    }

    func noteQuery() {
        guard !query.isEmpty, flow.pages.isEmpty, session?.place.start == nil else { return }
        if session == nil { startSession() } else { session?.place.query = query }
    }

    private func restores(_ page: FlowSheet) -> Bool {
        runsByID[page.spot] != nil && place(ofSheet: page.spot) == .panel && !runs.floating.contains(page.spot)
    }

    func startSession() {
        session = Session(place: SessionPlace(flow: flow, query: query), since: runs.clock.now())
    }

    func commitSession() {
        if let session, session.isWorthKeeping(at: runs.clock.now()) {
            window.add(session.place, at: runs.clock.now())
            keepInTimeline(session.place)
        }
        session = nil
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
        if !window.isWalking {
            let shown = SessionPlace(flow: flow, query: query)
            commitSession()
            if window.stops.first?.place.merges(with: shown) == true { _ = window.back() }
        }
        guard let stop = window.back() else {
            guard !window.isWhole else { return false }
            readSessions(older: true, thenBack: true)
            return true
        }
        restore(stop.place)
        if window.needsOlder { readSessions(older: true) }
        return true
    }

    func forwardSession() -> Bool {
        switch window.forward() {
        case nil: return false
        case .present: if openSheetID != nil { closeSheet(moving: isShown) }
        case .stop(let stop): restore(stop.place)
        }
        return true
    }

    func readSessions(older: Bool, thenBack: Bool = false) {
        guard sessionRead == .idle else {
            if thenBack { sessionRead = .reading(thenBack: true) }
            return
        }
        sessionRead = .reading(thenBack: thenBack)
        let timeline = runs.timeline
        let owner = Self.sessionsSpot
        let before = older ? window.oldest : nil
        let size = SessionWindow.size
        Task { [weak self] in
            let read = await Task.detached { timeline.sessions(of: owner, before: before, limit: size) }.value
            guard let self else { return }
            let goesBack = sessionRead == .reading(thenBack: true)
            sessionRead = .idle
            let stops = read.compactMap { entry in entry.session.map { SessionWindow.Stop(place: $0, at: entry.at) } }
            if older { window.take(older: stops, before: before, isWhole: read.count < size) } else { window.take(newest: stops, isWhole: read.count < size) }
            if goesBack, isShown, window.isWalking { _ = asOnePress { backSession() } }
        }
    }

    func stopWalking() {
        if sessionRead == .reading(thenBack: true) { sessionRead = .reading(thenBack: false) }
        window.stopWalking()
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
