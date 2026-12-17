import Foundation

extension SpotRuns {
    private static let sleepNames = [EventName.macSleep, EventName.macWake, EventName.displaySleep, EventName.displayWake]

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
        sleepLook.stop()
        allowSleep()
    }

    func macSleeps() {
        guard var watch = sleepWatch else {
            source?.allowSleep()
            return
        }
        let events = watch.sleeps(at: clock.now())
        sleepWatch = watch
        if events.isEmpty {
            source?.allowSleep()
        } else {
            let hold = SleepHold()
            sleepHold = hold
            tell(events)
            release(hold)
            if sleepHold != nil { sleepLimit.wait(until: clock.now().addingTimeInterval(SleepWatch.hold)) { [weak self] in self?.allowSleep() } }
        }
        planLook()
    }

    func macWoke() {
        guard var watch = sleepWatch, let source else { return }
        let events = watch.wakes(at: clock.now(), lit: source.readDisplays())
        sleepWatch = watch
        tell(events)
        lookAtDisplays()
    }

    func lookAtDisplays() {
        guard sleepWatch != nil else { return }
        sleepWatch?.lookSoon(at: clock.now())
        planLook()
    }

    private func look() {
        guard var watch = sleepWatch, let source else { return }
        let events = watch.looks(at: clock.now(), lit: source.readDisplays(), idle: source.inputIdleSeconds)
        sleepWatch = watch
        tell(events)
        planLook()
    }

    private func planLook() {
        guard let watch = sleepWatch else { return }
        sleepLook.wait(until: watch.nextLook(at: clock.now())) { [weak self] in self?.look() }
    }

    func release(_ hold: SleepHold) {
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
}
