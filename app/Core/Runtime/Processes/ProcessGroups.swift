import Foundation

public enum ProcessGroups {
    struct Group: Sendable {
        let id: pid_t
        let start: UInt64
    }

    static let limit = 1024
    private static let lock = NSLock()
    private static let checkPause: TimeInterval = 0.02
    nonisolated(unsafe) private static var groups: [Group] = []
    nonisolated(unsafe) private static var sentry: Sentry?
    nonisolated(unsafe) private static var sources: [any DispatchSourceSignal] = []

    static var live: [Group] {
        lock.withLock { groups }
    }

    public static func guarded(by sentry: Sentry) {
        let held = lock.withLock {
            self.sentry = sentry
            return groups
        }
        held.forEach(sentry.keep)
    }

    static func enter(_ id: pid_t) {
        guard id > 1, id != getpgrp() else { return }
        let group = Group(id: id, start: ProcessStart.of(id))
        let sentry = lock.withLock {
            groups.removeAll { $0.id == id || kill(-$0.id, 0) != 0 }
            groups.append(group)
            if groups.count > limit { groups.removeFirst(groups.count - limit) }
            return self.sentry
        }
        sentry?.keep(group)
    }

    static func leave(_ id: pid_t) {
        let sentry = lock.withLock {
            groups.removeAll { $0.id == id }
            return self.sentry
        }
        sentry?.drop(id)
    }

    public static func watch(pause: TimeInterval = 2) {
        lock.withLock {
            guard sources.isEmpty else { return }
            for number in [SIGINT, SIGTERM] {
                signal(number, SIG_IGN)
                let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
                source.setEventHandler {
                    stopEach(pause: pause)
                    exit(130)
                }
                source.resume()
                sources.append(source)
            }
        }
    }

    public static func end(pause: TimeInterval) {
        guard lock.withLock({ sentry == nil }) else { return }
        stopEach(pause: pause)
    }

    static func stopEach(pause: TimeInterval) {
        let ids = live.map(\.id)
        ids.forEach { kill(-$0, SIGTERM) }
        let deadline = Date().addingTimeInterval(pause)
        while ids.contains(where: { kill(-$0, 0) == 0 }), Date() < deadline { Thread.sleep(forTimeInterval: checkPause) }
        ids.forEach { kill(-$0, SIGKILL) }
    }
}
