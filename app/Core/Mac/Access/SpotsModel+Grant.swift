import Foundation

extension SpotsModel {
    static let grantKey = "grant"
    public static let settingsApp = "com.apple.systempreferences"
    static let grantPause: Duration = .seconds(1)
    static let grantTolerance: Duration = .milliseconds(250)

    public func grant(_ spot: String?, needs: [MacAccess]) -> Bool {
        !needs.isEmpty && start(spot.flatMap(found).map { AccessGrant($0, id: spot ?? "", steps: needs, opens: nil) } ?? AccessGrant(spot: spot, steps: needs))
    }

    public func endGrant() {
        guard grant != nil else { return }
        grant = nil
        grantWatch?.cancel()
        grantWatch = nil
        grantDrag = nil
        showGrantDrag()
        keepGrant()
        if let ask = runs.accessSheet, runs.floating.contains(ask) { land(ask) }
        readLocks()
        settingsBook.refresh()
    }

    public func resumeGrant() async {
        guard let kept = files.defaults.stringArray(forKey: Self.grantKey), let api = runs.api else { return }
        files.defaults.removeObject(forKey: Self.grantKey)
        guard var next = AccessGrant(kept: kept, spot: found) else { return }
        grantRestarted = next.restarted
        next.take(await api.system.read(next.steps, from: api.mac, browsers: config.browsers))
        _ = start(next)
    }

    public func nextGrantStep() {
        guard let step = grant?.step else { return }
        guard step.ask == .restart, grantAsked.contains(step) else {
            grantDrag = step.takesDrop ? step : nil
            showGrantDrag()
            return askStep()
        }
        grantRestarted.insert(step)
        rememberTries()
        keepGrant()
        let app = runs.api?.app
        Task { _ = await app?.restart() }
    }

    func grant(_ entry: Entry, for action: String? = nil, inWindow: Bool = false) {
        let steps = locks[entry.spot.id]?.steps(for: action) ?? []
        guard !steps.isEmpty else {
            _ = openSettings(at: .spotOf(entry.spot.id))
            return
        }
        var walk = AccessGrant(entry.spot, id: entry.spot.id, steps: steps, opens: action == nil ? entry.id : nil)
        walk.inWindow = inWindow
        _ = start(walk, from: entry.id)
    }

    func grantAfterInstall(_ entry: Entry) {
        readLocks { [weak self] in
            guard let self, locks[entry.spot.id]?.own.isEmpty == false else { return }
            asOnePress { grant(entry, inWindow: true) }
        }
    }

    func resume(_ walk: AccessGrant) {
        _ = start(walk, isNew: false)
    }

    private func found(_ id: String) -> Spot? {
        runsByID[id]?.spot ?? entry(id)?.spot
    }

    private func start(_ next: AccessGrant, from source: String? = nil, isNew: Bool = true) -> Bool {
        grantWatch?.cancel()
        let ask = runs.accessSheet
        var next = next
        next.remember(asked: grantAsked, restarted: grantRestarted)
        next.inWindow = next.inWindow || grant?.inWindow == true
            || ask.map { !runs.floating.contains($0) && openSheetID != $0 } == true && settingsBook.isOpen && (isPanelHidden || isHubOpen)
        grant = next.step == nil ? nil : next
        keepGrant()
        guard grant != nil else { return true }
        if let ask {
            switch grantPlace {
            case .alert: host.alert(next)
            case .floating: runsByID[ask]?.showOnce()
            case .panel where openSheetID == ask: runsByID[ask]?.showOnce()
            case .panel:
                if isNew { runsByID[ask]?.forgetAnswer() }
                present(FlowSheet(spot: ask, source: source))
            }
        }
        grantWatch = nil
        if frontApp == Self.settingsApp { watchGrant() }
        return true
    }

    private func finish(_ done: AccessGrant) {
        let press = done.opens
        endGrant()
        toast(ToastNote(words: done.name.map { "\($0) is ready" } ?? "Openspot can use \(MacAccess.names(done.steps))"), of: done.spot ?? "")
        guard let press else { return }
        if let id = done.spot, locks[id] != nil { locks[id] = nil }
        if openSheetID == runs.accessSheet { closeSheet(moving: false) }
        guard let entry = entry(press) else { return }
        guard entry.kind.opensSheet, !entry.spot.opensToKeys else { return }
        runsByID[press]?.forgetAnswer()
        self.press(press)
    }

    func take(_ statuses: [MacAccess: AccessStatus]) {
        guard var next = grant else { return }
        next.take(statuses)
        grantRestarted.subtract(next.done)
        guard next != grant else { return }
        grant = next
        showGrantDrag()
        guard next.step != nil else { return finish(next) }
        keepGrant()
        showStep(next)
        settingsBook.refresh()
    }

    private func showGrantDrag() {
        let step = frontApp == Self.settingsApp ? grant?.step : nil
        host.showAccessDrag(into: step == grantDrag ? step : nil)
    }

    private func showStep(_ next: AccessGrant) {
        if grantPlace == .alert { return host.alert(next) }
        if let ask = runs.accessSheet { runsByID[ask]?.showOnce() }
        if isPanelHidden, frontApp != Self.settingsApp { showWindow() }
    }

    private func keepGrant() {
        if let grant, grant.step?.ask == .restart {
            files.defaults.set(grant.kept, forKey: Self.grantKey)
        } else {
            files.defaults.removeObject(forKey: Self.grantKey)
        }
    }

    public func frontAppChanged(to id: String?) {
        frontApp = id
        guard grant != nil else { return }
        showGrantDrag()
        if id == Self.settingsApp {
            if !isPanelHidden, !isHubOpen { host.dismiss() }
            if grantWatch == nil { watchGrant() }
        } else if let watch = grantWatch {
            watch.cancel()
            grantWatch = nil
            readGrant()
        }
    }

    func readGrant() {
        guard let read = grantRead else { return }
        Task { [weak self] in
            let statuses = await read()
            self?.take(statuses)
        }
    }

    private var grantRead: (@Sendable () async -> [MacAccess: AccessStatus])? {
        guard let api = runs.api, let steps = grant?.steps else { return nil }
        let browsers = config.browsers
        return { await api.system.read(steps, from: api.mac, browsers: browsers) }
    }

    private var grantPlace: GrantPlace {
        grant?.inWindow == true ? .alert : runs.accessSheet.map(runs.floating.contains) == true ? .floating : .panel
    }

    private func rememberTries() {
        grant?.remember(asked: grantAsked, restarted: grantRestarted)
        if let ask = runs.accessSheet { runsByID[ask]?.showOnce() }
    }

    private func askStep() {
        guard let step = grant?.step, let api = runs.api, let read = grantRead else { return }
        if step.ask == .restart {
            grantAsked.insert(step)
            rememberTries()
        }
        let (mac, browsers) = (api.mac, config.browsers)
        if grantPlace == .panel, !isPanelHidden { host.dismiss() }
        Task.detached { [weak self] in
            var asked = true
            if step == .automation, let reads = mac.reads {
                let source = ReadSources(mac: reads)
                var refused = false
                for app in source.automated(browsers: browsers) {
                    let found = await source.access(of: app, browsers: browsers, asks: true)
                    refused = refused || found.contains { $0.value("access") == AccessStatus.denied.rawValue }
                }
                if refused { asked = await mac.accesses?.ask(for: step) != nil }
            } else if let answer = await mac.accesses?.ask(for: step) {
                api.system.take(answer, of: step)
            } else {
                asked = false
            }
            guard await self?.grant != nil else { return }
            let statuses = await read()
            await self?.answered(step, statuses: statuses, asked: asked)
        }
    }

    private func answered(_ step: MacAccess, statuses: [MacAccess: AccessStatus], asked: Bool) {
        take(statuses)
        guard asked, grant?.step == step else { return }
        switch grantPlace {
        case .alert: if let grant { host.alert(grant) }
        case .panel: showWindow()
        case .floating: break
        }
    }

    private func watchGrant() {
        guard let read = grantRead else { return }
        let clock = runs.clock
        grantWatch = Task.detached { [weak self] in
            while !Task.isCancelled {
                do { try await clock.sleep(Self.grantPause, Self.grantTolerance) } catch { return }
                let statuses = await read()
                guard !Task.isCancelled else { return }
                await self?.take(statuses)
            }
        }
    }
}
