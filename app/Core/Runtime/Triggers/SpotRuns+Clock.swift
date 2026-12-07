import Foundation

extension SpotRuns {
    func updateClock() {
        watchMac()
        watchClipboard()
        watchLoad()
        schedule(tick())
    }

    private func tick() -> Date? {
        let time = clock.now()
        var due: Date?
        for run in byID.values {
            let on = run.spot.triggers
            guard on.shows else { continue }
            let isWanted = run.isWanted
            if on.waitsForEvents {
                if !isWanted {
                    run.clockShown = nil
                } else if run.clockShown == nil {
                    run.clockShown = time
                    run.show(need: .clock, event: .want)
                }
                continue
            }
            guard isWanted, let seconds = on.every.map(TimeInterval.init) else { continue }
            if let last = run.clockShown, time.timeIntervalSince(last) < seconds {
                due = min(due ?? .distantFuture, last.addingTimeInterval(seconds))
            } else {
                run.clockShown = time
                run.show(need: .clock, event: .clock)
                due = min(due ?? .distantFuture, time.addingTimeInterval(seconds))
            }
        }
        return due
    }

    private func schedule(_ due: Date?) {
        guard due != clockWatch.due || !clockWatch.isWaiting && due != nil else { return }
        clockWatch.wait(until: hasQuit ? nil : due) { [weak self] in self?.updateClock() }
    }
}
