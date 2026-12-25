import Foundation

public final class SpotCallers: @unchecked Sendable {
    private let lock = NSLock()
    private var groups: [pid_t: (caller: SpotCaller, start: UInt64)] = [:]

    private static let sandboxCheck: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32)? =
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "sandbox_check").map { unsafeBitCast($0, to: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32).self) }

    static func isSandboxed(_ process: pid_t) -> Bool {
        sandboxCheck?(process, nil, 0) == 1
    }

    static func isSandboxedApart(_ process: pid_t) -> Bool {
        isSandboxed(process) && !isSandboxed(getpid())
    }

    public init() {}

    public func issue(for spot: Spot, reason: String? = nil, keepsFix: Bool = false) -> SpotCaller {
        SpotCaller(spot: spot, reason: reason, keepsFix: keepsFix)
    }

    func attach(_ process: ScriptProcess, to caller: SpotCaller) {
        caller.limit = process.limit
        process.onStart { [self] group in enter(group, caller: caller) }
        process.onGroupEnd { [self] in release(caller) }
    }

    func lend(_ process: ScriptProcess, to caller: SpotCaller) {
        process.onStart { [self] group in
            let start = Self.start(of: group)
            lock.withLock { groups[group] = (caller, start) }
        }
        process.onGroupEnd { [self] in drop(caller) }
    }

    func enter(_ group: pid_t, caller: SpotCaller) {
        let start = Self.start(of: group)
        lock.withLock {
            guard !caller.hasEnded else { return }
            caller.group = (group, start)
            groups[group] = (caller, start)
        }
    }

    func release(_ caller: SpotCaller) {
        caller.end()
        drop(caller)
    }

    private func drop(_ caller: SpotCaller) {
        lock.withLock {
            for (group, held) in groups where held.caller === caller && kill(-group, 0) != 0 { groups[group] = nil }
        }
    }

    public func caller(of peer: pid_t) -> SpotCaller? {
        let born = Self.start(of: peer)
        let group = getpgid(peer)
        guard group > 0, born != 0, Self.start(of: peer) == born else { return nil }
        return lock.withLock {
            guard let held = groups[group] else { return nil }
            guard kill(group, 0) != 0 || Self.start(of: group) == held.start else {
                groups[group] = nil
                return nil
            }
            return held.caller
        }
    }

    private static func start(of id: pid_t) -> UInt64 {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(id, RUSAGE_INFO_V2, $0) }
        }
        return result == 0 ? info.ri_proc_start_abstime : 0
    }
}
