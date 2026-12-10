import Foundation

public final class SpotCallers: Sendable {
    private static let sandboxCheck: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32)? =
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "sandbox_check").map { unsafeBitCast($0, to: (@convention(c) (pid_t, UnsafePointer<CChar>?, Int32) -> Int32).self) }

    static func isSandboxed(_ process: pid_t) -> Bool {
        sandboxCheck?(process, nil, 0) == 1
    }

    static func isSandboxedApart(_ process: pid_t) -> Bool {
        isSandboxed(process) && !isSandboxed(getpid())
    }

    public init() {}

    func issue(for spot: Spot, call: UUID = UUID(), reason: String? = nil, request: SpotCaller.Request? = nil, keepsFix: Bool = false) -> SpotCaller {
        SpotCaller(spot: spot, call: call, reason: reason, request: request, keepsFix: keepsFix)
    }

    public func caller(of peer: pid_t) -> SpotCaller? {
        ProcessGroups.member(of: peer)?.caller
    }
}
