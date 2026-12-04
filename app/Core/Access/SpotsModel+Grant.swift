import Foundation

extension SpotsModel {
    static let grantKey = "grant"
    static let grantPause: Duration = .seconds(1)
    static let grantTolerance: Duration = .milliseconds(250)

    public func grant(_ spot: String?, needs: [MacAccess]) -> Bool {
        !needs.isEmpty && start(AccessGrant(spot: spot, steps: needs))
    }

    public func endGrant() {
        guard grant != nil else { return }
        grantWatch?.cancel()
        grantWatch = nil
        grant = nil
        grantPress = nil
        keepGrant()
        readWaiting()
        settingsBook.refresh()
    }

    public func resumeGrant() async {
        guard let kept = files.defaults.stringArray(forKey: Self.grantKey), let api = runs.api else { return }
        files.defaults.removeObject(forKey: Self.grantKey)
        guard var next = AccessGrant(kept: kept) else { return }
        next.take(await api.system.read(next.steps, from: api.mac, browsers: config.browsers))
        _ = start(next)
    }

    public func askGrant() {
        askStep()
    }

    func askAccess(of entry: Entry, for action: String? = nil, opensSettings: Bool = true) {
        guard let api = runs.api else { return }
        let (spot, browsers) = (entry.spot, config.browsers)
        Task { [weak self] in
            let statuses = await api.system.read(from: api.mac, browsers: browsers).statuses
            let standing = SpotStanding(spot, statuses: statuses, last: [:], refused: [:])
            let needs = action.flatMap { standing.lockedActions[$0] } ?? standing.missing
            guard let self else { return }
            guard !needs.isEmpty else {
                if opensSettings { openSettings(at: .spotOf(spot.id)) }
                return
            }
            asOnePress {
                grantPress = action == nil ? entry.id : nil
                _ = start(AccessGrant(spot: spot.id, steps: needs), from: entry.id)
            }
        }
    }

    private func start(_ asked: AccessGrant, from source: String? = nil) -> Bool {
        var next = asked
        if let id = next.spot, let spot = sheets[id]?.spot ?? entry(id)?.spot {
            next.whys = Dictionary(spot.needs.compactMap { need in need.why.map { (need.access, $0) } }) { first, _ in first }
            next.name = spot.name
        }
        grantWatch?.cancel()
        grant = next.step == nil ? nil : next
        keepGrant()
        guard grant != nil else { return true }
        if let ask = runs.accessSheet {
            if openSheetID == ask { sheets[ask]?.showOnce() } else { present(FlowSheet(spot: ask, source: source)) }
        }
        watchGrant()
        return true
    }

    private func finish(_ done: AccessGrant) {
        let press = grantPress
        endGrant()
        toast(ToastNote(words: done.name.map { "\($0) can run now" } ?? "Openspot has \(MacAccess.names(done.steps))"), of: done.spot ?? "")
        guard let press else { return }
        if let id = done.spot, waiting.contains(id) { waiting.remove(id) }
        if openSheetID == runs.accessSheet { closeSheet(moving: false) }
        self.press(press)
    }

    func take(_ statuses: [MacAccess: AccessStatus]) {
        guard var next = grant else { return }
        next.take(statuses)
        guard next != grant else { return }
        for access in next.done.subtracting(grant?.done ?? []) { runs.raise(.named(EventName.accessChange, value: access.rawValue, showsEachSpot: true)) }
        grant = next
        guard next.step != nil else { return finish(next) }
        keepGrant()
        askStep()
        settingsBook.refresh()
    }

    private func keepGrant() {
        if let grant, grant.step?.needsRestart == true {
            files.defaults.set(grant.kept, forKey: Self.grantKey)
        } else {
            files.defaults.removeObject(forKey: Self.grantKey)
        }
    }

    private func askStep() {
        guard let step = grant?.step, let accesses = runs.api?.mac.accesses else { return }
        Task.detached { await accesses.ask(for: step) }
    }

    private func watchGrant() {
        guard let api = runs.api, let steps = grant?.steps else { return }
        let (clock, browsers) = (runs.clock, config.browsers)
        grantWatch = Task.detached { [weak self] in
            while !Task.isCancelled {
                do { try await clock.sleep(Self.grantPause, Self.grantTolerance) } catch { return }
                let statuses = await api.system.read(steps, from: api.mac, browsers: browsers)
                guard !Task.isCancelled else { return }
                await self?.take(statuses)
            }
        }
    }
}
