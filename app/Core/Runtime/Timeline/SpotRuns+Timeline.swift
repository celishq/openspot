import Foundation

extension SpotRuns {
    static let timelineHold: TimeInterval = 60

    public nonisolated var timelinePictures: @Sendable (String) -> Data? {
        { [timeline, clock] id in
            guard !timeline.isLocked(at: clock.now()), let entry = timeline.entry(id), entry.forgotten == nil else { return nil }
            return timeline.picture(of: entry)
        }
    }

    func timelineUsed() {
        timelineUse = clock.now()
        guard let rest = timelineRest, (timelineWatch.due ?? .distantFuture) > rest else { return }
        waitTimeline(until: nil)
    }

    private var timelineRest: Date? {
        timelineUse.map { $0.addingTimeInterval(Self.timelineHold) }.flatMap { $0 > clock.now() ? $0 : nil }
    }

    private func tendTimeline() {
        let time = clock.now()
        let isIdle = timelineRest == nil
        let timeline = timeline
        Task.detached { [weak self] in
            let due = timeline.cut(at: time)
            if isIdle { timeline.unload() }
            await self?.waitTimeline(until: due)
        }
    }

    private func waitTimeline(until due: Date?) {
        guard !hasQuit else { return }
        timelineWatch.wait(until: [due, timelineRest].compactMap { $0 }.min()) { [weak self] in self?.tendTimeline() }
    }

    func timelineUnlocked() {
        for reader in timeline.readers() {
            guard let run = byID[reader], run.isOpen else { continue }
            run.show(need: .change)
        }
    }

    func timelineChanged(_ spot: String, by changer: String?) {
        timelineReader?()
        for reader in timeline.readers(of: spot) where reader != changer {
            guard let run = byID[reader], run.isOpen else { continue }
            run.show(need: .change)
        }
    }
}
