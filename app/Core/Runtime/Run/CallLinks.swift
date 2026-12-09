import Foundation

public final class CallLinks: @unchecked Sendable {
    private struct Grant {
        let callLink: CallLink
        var group: (id: pid_t, start: UInt64)?
    }

    private let lock = NSLock()
    private var groups: [pid_t: CallLink] = [:]
    private var grants: [String: Grant] = [:]
    private var place: String?

    private static let sandboxCheck: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32)? =
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "sandbox_check").map { unsafeBitCast($0, to: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32).self) }

    static func isSandboxed(_ process: pid_t) -> Bool {
        sandboxCheck?(process, nil, 0) == 1
    }

    static func isSandboxedApart(_ process: pid_t) -> Bool {
        isSandboxed(process) && !isSandboxed(getpid())
    }

    public init() {}

    public func issue(for spot: Spot, reason: String? = nil, keepsFix: Bool = false) -> CallLink {
        CallLink(spot: spot, request: CallLink.Request(reason: reason), keepsFix: keepsFix)
    }

    func issue(for spot: Spot, request: CallLink.Request, keepsFix: Bool = false) -> CallLink {
        CallLink(spot: spot, request: request, keepsFix: keepsFix)
    }

    @MainActor
    func lend(_ call: Call, within run: CallLink) -> String? {
        guard let group = run.group else { return nil }
        let link = CallLink(spot: run.spot, request: CallLink.Request(call))
        link.attach(call)
        link.runs = run.runs
        link.process = run.process
        link.group = group
        return lock.withLock {
            grants[link.token] = Grant(callLink: link, group: group)
            return place.map { link.token + LinkValue.separator + $0 } ?? link.token
        }
    }

    func revoke(_ value: String) {
        let token = LinkValue.token(of: value)
        lock.withLock { grants[token] = nil }
    }

    var grantCount: Int {
        lock.withLock { grants.count }
    }

    func serve(at path: String) {
        lock.withLock { place = path }
    }

    func leave(_ path: String) {
        lock.withLock { if place == path { place = nil } }
    }

    func attach(_ process: ScriptProcess, to callLink: CallLink) {
        grant(callLink.token, to: callLink, for: process)
        callLink.process = process
        process.onStart { [self] group in enter(group, callLink: callLink) }
        process.onExit { [self] _ in release(callLink) }
    }

    func lend(_ callLink: CallLink, to process: ScriptProcess) {
        grant(UUID().uuidString, to: callLink, for: process)
    }

    private func grant(_ token: String, to callLink: CallLink, for process: ScriptProcess) {
        let place = lock.withLock { () -> String? in
            grants[token] = Grant(callLink: callLink)
            return self.place
        }
        process.link = place.map { token + LinkValue.separator + $0 } ?? token
        process.onStart { [self] group in
            let start = ProcessStart.of(group)
            lock.withLock { grants[token]?.group = (group, start) }
        }
        process.onExit { [self] _ in
            lock.withLock { grants[token] = nil }
        }
    }

    func enter(_ group: pid_t, callLink: CallLink) {
        let start = ProcessStart.of(group)
        lock.withLock {
            for (other, held) in groups where held.hasEnded && kill(-other, 0) != 0 {
                groups[other] = nil
            }
            for (token, grant) in grants where grant.group.map({ kill(-$0.id, 0) != 0 }) ?? false {
                grants[token] = nil
            }
            guard !callLink.hasEnded else { return }
            callLink.group = (group, start)
            groups[group] = callLink
        }
    }

    func release(_ callLink: CallLink) {
        callLink.end()
        lock.withLock {
            guard let group = callLink.group?.id, groups[group] === callLink else { return }
            groups[group] = nil
        }
    }

    public func link(of peer: pid_t) -> CallLink? {
        let group = getpgid(peer)
        guard group > 0 else { return nil }
        return lock.withLock {
            guard let callLink = groups[group] else { return nil }
            guard kill(group, 0) != 0 || ProcessStart.of(group) == callLink.group?.start else {
                groups[group] = nil
                return nil
            }
            return callLink
        }
    }

    public func link(_ value: String, peer: pid_t) -> CallLink? {
        let token = LinkValue.token(of: value)
        return lock.withLock {
            guard let grant = grants[token], let held = grant.group, Self.descends(peer, from: held.id) else { return nil }
            guard kill(held.id, 0) != 0 || ProcessStart.of(held.id) == held.start else {
                grants[token] = nil
                return nil
            }
            return grant.callLink
        }
    }

    private static func descends(_ process: pid_t, from group: pid_t) -> Bool {
        var current = process
        for _ in 0..<64 {
            guard current > 1 else { return false }
            if getpgid(current) == group { return true }
            var info = proc_bsdinfo()
            guard proc_pidinfo(current, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size)) == Int32(MemoryLayout<proc_bsdinfo>.size) else { return false }
            current = pid_t(info.pbi_ppid)
        }
        return false
    }
}
