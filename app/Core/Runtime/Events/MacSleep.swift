import Foundation

@MainActor
final class MacSleep {
    private let clock: RunClock
    private let source: () -> (any MacEvents)?
    private let tell: ([SleepWatch.Event]) -> Void
    private let nextLook: DueWatch
    private let limit: DueWatch
    private var watch: SleepWatch?
    private(set) var hold: SleepHold?

    init(clock: RunClock, source: @escaping () -> (any MacEvents)?, tell: @escaping ([SleepWatch.Event]) -> Void) {
        self.clock = clock
        self.source = source
        self.tell = tell
        nextLook = DueWatch(clock: clock, leeway: .milliseconds(50))
        limit = DueWatch(clock: clock, leeway: .milliseconds(50))
    }

    nonisolated deinit {}

    var isWatched: Bool {
        watch != nil
    }

    func start() {
        guard let source = source() else { return stop() }
        if watch == nil { watch = SleepWatch(lit: source.readDisplays()) }
    }

    func stop() {
        watch = nil
        nextLook.stop()
        allow()
    }

    func sleeps() {
        guard var watch else {
            source()?.allowSleep()
            return
        }
        let events = watch.sleeps(at: clock.now())
        self.watch = watch
        if events.isEmpty {
            source()?.allowSleep()
        } else {
            let hold = SleepHold()
            self.hold = hold
            tell(events)
            release(hold)
            if self.hold != nil { limit.wait(until: clock.now().addingTimeInterval(SleepWatch.hold)) { [weak self] in self?.allow() } }
        }
        planLook()
    }

    func wakes() {
        guard var watch, let source = source() else { return }
        let events = watch.wakes(at: clock.now(), lit: source.readDisplays())
        self.watch = watch
        tell(events)
        lookAtDisplays()
    }

    func lookAtDisplays() {
        guard watch != nil else { return }
        watch?.lookSoon(at: clock.now())
        planLook()
    }

    func release(_ hold: SleepHold) {
        hold.waiting -= 1
        if hold.waiting == 0, self.hold === hold { allow() }
    }

    private func look() {
        guard var watch, let source = source() else { return }
        let events = watch.looks(at: clock.now(), lit: source.readDisplays(), idle: source.inputIdleSeconds)
        self.watch = watch
        tell(events)
        planLook()
    }

    private func planLook() {
        guard let watch else { return }
        nextLook.wait(until: watch.nextLook(at: clock.now())) { [weak self] in self?.look() }
    }

    private func allow() {
        guard hold != nil else { return }
        hold = nil
        limit.stop()
        source()?.allowSleep()
    }
}
