import Foundation

extension SpotRuns {
    func runSchedule() {
        scheduleWatch.stop()
        guard !hasQuit else { return }
        if !schedule.isRead { schedule.read() }
        let time = clock.now()
        var next: Date?
        var isChanged = false
        var kept = Set<String>()
        for run in byID.values {
            let id = run.spot.id
            let isAllowed = mayRunAlone(id)
            if schedule.isAllowed(id) { kept.insert(id) }
            for binding in run.spot.bindings { kept.insert(SpotSchedule.key(joining: id, and: binding.spot)) }
            for line in run.spot.triggers.schedule {
                kept.insert(SpotSchedule.key(line, of: id))
                guard let last = schedule.last(line, of: id) else {
                    schedule.ran(line, of: id, at: time)
                    isChanged = true
                    next = Self.earlier(next, line.next(after: time))
                    continue
                }
                guard let due = line.next(after: last) else { continue }
                if due <= time, !isAllowed {
                    if scheduleAsks.insert(id).inserted { onHeldRun(id) }
                } else if due <= time {
                    schedule.ran(line, of: id, at: time)
                    isChanged = true
                    let late = String(max(0, Int(time.timeIntervalSince(due))))
                    run.trigger(ScriptEntry.schedule.message([line.text], [late]), key: "\(ScriptEntry.schedule.name).\(line.text)")
                    next = Self.earlier(next, line.next(after: time))
                } else {
                    next = Self.earlier(next, due)
                }
            }
        }
        if byID.values.contains(where: { !$0.spot.isBuiltIn && $0.spot.host == nil }), schedule.keep(only: kept) { isChanged = true }
        if isChanged { schedule.write() }
        scheduleWatch.wait(until: next) { [weak self] in self?.runSchedule() }
    }

    func mayRunAlone(_ id: String) -> Bool {
        !unreviewed.contains(id) || schedule.isAllowed(id)
    }

    public func allowSchedule(of id: String) {
        if !schedule.isRead { schedule.read() }
        schedule.allow(id, at: clock.now())
        schedule.write()
        runSchedule()
        onChannelChange(.takers)
    }

    private static func earlier(_ one: Date?, _ two: Date?) -> Date? {
        guard let one else { return two }
        guard let two else { return one }
        return min(one, two)
    }
}
