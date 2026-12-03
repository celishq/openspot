import Foundation

extension SpotRuns {
    private static let sleepNames = SpotEvent.all.filter(\.acts).map(\.name)

    var watchesSleep: Bool {
        sleepWatch != nil
    }

    func watchSleep() {
        let isWanted = Self.sleepNames.contains { macWatch?.watches($0) == true }
        guard let source, isWanted, !hasQuit else { return stopSleepWatch() }
        if sleepWatch == nil { sleepWatch = SleepWatch(lit: source.readDisplays()) }
    }

    func stopSleepWatch() {
        sleepWatch = nil
        sleepLooks = []
        sleepLook.stop()
        allowSleep()
    }

    func macSleeps() {
        guard var watch = sleepWatch else {
            source?.allowSleep()
            return
        }
        let events = watch.sleeps(at: now())
        sleepWatch = watch
        sleepLooks = []
        if events.isEmpty {
            source?.allowSleep()
        } else {
            let hold = SleepHold()
            sleepHold = hold
            tell(events)
            release(hold)
            if sleepHold != nil { sleepLimit.wait(until: now().addingTimeInterval(SleepWatch.hold), from: now()) { [weak self] in self?.allowSleep() } }
        }
        planLook()
    }

    func macWoke() {
        guard var watch = sleepWatch, let source else { return }
        let events = watch.wakes(at: now(), lit: source.readDisplays())
        sleepWatch = watch
        tell(events)
        lookAtDisplays()
    }

    func lookAtDisplays() {
        guard sleepWatch != nil else { return }
        let time = now()
        sleepLooks = SleepWatch.looks.map(time.addingTimeInterval)
        planLook()
    }

    private func look() {
        guard var watch = sleepWatch, let source else { return }
        let time = now()
        sleepLooks.removeAll { $0 <= time }
        let events = watch.looks(at: time, lit: source.readDisplays(), idle: source.inputIdleSeconds)
        sleepWatch = watch
        tell(events)
        planLook()
    }

    private func planLook() {
        guard let watch = sleepWatch else { return }
        let time = now()
        let poll = watch.sleptAt == nil ? nil : time.addingTimeInterval(SleepWatch.poll)
        let next = ([poll, watch.finishesAt, sleepLooks.first] as [Date?]).compactMap { $0 }.min()
        sleepLook.wait(until: next, from: time) { [weak self] in self?.look() }
    }

    private func release(_ hold: SleepHold) {
        hold.waiting -= 1
        if hold.waiting == 0, sleepHold === hold { allowSleep() }
    }

    private func allowSleep() {
        guard sleepHold != nil else { return }
        sleepHold = nil
        sleepLimit.stop()
        source?.allowSleep()
    }

    private func tell(_ events: [SleepWatch.Event]) {
        for event in events {
            switch event {
            case .sleep(let isHeld): tell(EventName.macSleep, nil, holds: isHeld)
            case .wake:
                tell(EventName.macWake, nil)
                askHeld()
            case .dark(let name): tell(EventName.displaySleep, name)
            case .lit(let name):
                tell(EventName.displayWake, name)
                askHeld()
            }
        }
    }

    private func askHeld() {
        for id in heldAsks.sorted() where scheduleAsks.insert(id).inserted { onScheduleAsk(id) }
        heldAsks = []
    }

    private func tell(_ name: String, _ value: String?, holds: Bool = false) {
        if !schedule.isRead { schedule.read() }
        for sheet in sheets.values where sheet.spot.triggers.runs(name, value: value) {
            let id = sheet.spot.id
            guard !unreviewed.contains(id) || schedule.isAllowed(id) else {
                heldAsks.insert(id)
                if name != EventName.macSleep, name != EventName.displaySleep { askHeld() }
                continue
            }
            let message = ScriptEntry.event(name).message(value.map { [$0] } ?? [])
            guard holds, let hold = sleepHold else {
                sheet.trigger(message, key: name)
                continue
            }
            hold.waiting += 1
            sheet.trigger(message, key: name) { [weak self] _ in self?.release(hold) }
        }
    }
}
