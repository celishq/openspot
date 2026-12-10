import Foundation

public enum ProcessGroups {
    struct Member: Sendable {
        let group: pid_t
        let start: UInt64
        let caller: SpotCaller
        let first: SpotCaller?

        var rights: SpotCaller {
            guard let first, !first.hasEnded else { return caller }
            return first
        }
    }

    static let limit = 1024
    static let refusal = "Openspot runs \(limit) programs of spots already, so it did not start one more. Stop one, then try again."
    private static let lock = NSLock()
    nonisolated(unsafe) private static var members: [pid_t: Member] = [:]
    nonisolated(unsafe) private static var sentry: Sentry?

    public static func guarded(by sentry: Sentry) {
        let held = lock.withLock {
            self.sentry = sentry
            return Array(members.values)
        }
        held.forEach { sentry.keep($0.group, start: $0.start) }
    }

    static var live: [(group: pid_t, start: UInt64)] {
        lock.withLock { members.values.map { ($0.group, $0.start) } }
    }

    static func own(_ script: ScriptProcess, as caller: SpotCaller, first: SpotCaller? = nil) {
        script.onStart { [weak script] group in
            guard !enter(group, as: caller, first: first) else { return }
            script?.stop(because: SpotError.failed(1, refusal))
        }
        script.onStop {
            caller.end()
            first?.end()
        }
        script.onGroupEnd { group in
            leave(group, of: caller)
            caller.end()
        }
    }

    private static func enter(_ group: pid_t, as caller: SpotCaller, first: SpotCaller?) -> Bool {
        guard group > 1, group != getpgrp() else { return false }
        let member = Member(group: group, start: ProcessStart.of(group), caller: caller, first: first)
        let sentry: Sentry?? = lock.withLock {
            guard members[group] != nil || members.count < limit else { return nil }
            members[group] = member
            return .some(self.sentry)
        }
        guard let sentry else { return false }
        sentry?.keep(group, start: member.start)
        return true
    }

    private static func leave(_ group: pid_t, of caller: SpotCaller) {
        let sentry: Sentry?? = lock.withLock {
            guard members[group]?.caller === caller else { return nil }
            members[group] = nil
            return .some(self.sentry)
        }
        if let sentry { sentry?.drop(group) }
    }

    static func member(of peer: pid_t) -> Member? {
        for node in ProcessTree.line(from: peer) {
            if let member = lock.withLock({ members[node.id] }), member.start == node.start { return member }
        }
        return nil
    }
}
