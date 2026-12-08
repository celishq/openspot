import Foundation

public final class SpotCallers: @unchecked Sendable {
    private struct Grant {
        let caller: SpotCaller
        var group: (id: pid_t, start: UInt64)?
    }

    private let lock = NSLock()
    private var groups: [pid_t: SpotCaller] = [:]
    private var grants: [String: Grant] = [:]
    private var socket: RunSocket?
    private weak var api: CommandAPI?

    private static let sandboxCheck: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32)? =
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "sandbox_check").map { unsafeBitCast($0, to: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32).self) }

    static func isSandboxed(_ process: pid_t) -> Bool {
        sandboxCheck?(process, nil, 0) == 1
    }

    static func isSandboxedApart(_ process: pid_t) -> Bool {
        isSandboxed(process) && !isSandboxed(getpid())
    }

    public init() {}

    deinit {
        socket?.close()
    }

    public func issue(for spot: Spot, reason: String? = nil, keepsFix: Bool = false) -> SpotCaller {
        SpotCaller(spot: spot, reason: reason, keepsFix: keepsFix)
    }

    func serve(by api: CommandAPI) {
        lock.withLock { self.api = api }
    }

    func attach(_ process: ScriptProcess, to caller: SpotCaller) {
        grant(caller.link, to: caller, for: process)
        caller.process = process
        process.onStart { [self] group in enter(group, caller: caller) }
        process.onExit { [self] _ in release(caller) }
    }

    func lend(_ caller: SpotCaller, to process: ScriptProcess) {
        grant(UUID().uuidString, to: caller, for: process)
    }

    private func grant(_ token: String, to caller: SpotCaller, for process: ScriptProcess) {
        let place = lock.withLock { () -> String? in
            grants[token] = Grant(caller: caller)
            if socket == nil, let api { socket = RunSocket { CommandSocket.serve($0, caller: nil, api) } }
            return socket?.path
        }
        process.link = place.map { token + RunLink.separator + $0 }
        process.onStart { [self] group in
            let start = Self.start(of: group)
            lock.withLock { grants[token]?.group = (group, start) }
        }
        process.onExit { [self] _ in
            lock.withLock {
                guard let group = grants[token]?.group?.id, kill(-group, 0) != 0 else { return }
                grants[token] = nil
            }
        }
    }

    func enter(_ group: pid_t, caller: SpotCaller) {
        let start = Self.start(of: group)
        lock.withLock {
            for (other, held) in groups where held.hasEnded && kill(-other, 0) != 0 {
                groups[other] = nil
            }
            for (token, grant) in grants where grant.group.map({ kill(-$0.id, 0) != 0 }) ?? false {
                grants[token] = nil
            }
            guard !caller.hasEnded else { return }
            caller.group = (group, start)
            groups[group] = caller
        }
    }

    func release(_ caller: SpotCaller) {
        caller.end()
        lock.withLock {
            guard let group = caller.group?.id, kill(-group, 0) != 0 else { return }
            if groups[group] === caller { groups[group] = nil }
        }
    }

    public func caller(of peer: pid_t) -> SpotCaller? {
        let group = getpgid(peer)
        guard group > 0 else { return nil }
        return lock.withLock {
            guard let caller = groups[group] else { return nil }
            guard kill(group, 0) != 0 || Self.start(of: group) == caller.group?.start else {
                groups[group] = nil
                return nil
            }
            return caller
        }
    }

    public func caller(linked link: String, peer: pid_t) -> SpotCaller? {
        let token = RunLink.token(of: link)
        return lock.withLock {
            guard let grant = grants[token], let held = grant.group, Self.descends(peer, from: held.id) else { return nil }
            guard kill(held.id, 0) != 0 || Self.start(of: held.id) == held.start else {
                grants[token] = nil
                return nil
            }
            return grant.caller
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

    private static func start(of id: pid_t) -> UInt64 {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(id, RUSAGE_INFO_V2, $0) }
        }
        return result == 0 ? info.ri_proc_start_abstime : 0
    }
}
