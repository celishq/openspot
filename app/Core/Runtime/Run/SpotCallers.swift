import Foundation

public final class SpotCallers: @unchecked Sendable {
    static let tokenLimit = 4096
    static let endedLimit = 1024

    private let lock = NSLock()
    private var tokens: [String: SpotCaller] = [:]
    private var ended: [String: SpotCaller] = [:]
    private var endedOrder: [String] = []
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

    func issue(for spot: Spot, call: UUID = UUID(), reason: String? = nil, request: SpotCaller.Request? = nil, keepsFix: Bool = false) -> SpotCaller {
        let caller = SpotCaller(spot: spot, call: call, reason: reason, request: request, keepsFix: keepsFix)
        lock.withLock { if tokens.count < Self.tokenLimit { tokens[caller.link] = caller } }
        return caller
    }

    func revoke(_ caller: SpotCaller) {
        caller.end()
        lock.withLock {
            guard tokens[caller.link] === caller else { return }
            tokens[caller.link] = nil
            ended[caller.link] = caller
            endedOrder.append(caller.link)
            if endedOrder.count > Self.endedLimit { ended[endedOrder.removeFirst()] = nil }
        }
    }

    var tokenCount: Int {
        lock.withLock { tokens.count }
    }

    func serve(by api: CommandAPI) {
        lock.withLock { self.api = api }
    }

    func channel(for caller: SpotCaller) -> RunChannel? {
        lock.withLock { api }.flatMap { caller.channel(serving: $0) }
    }

    public func caller(of peer: pid_t) -> SpotCaller? {
        ProcessGroups.caller(of: peer)
    }

    public func caller(linked link: String, peer: pid_t) -> SpotCaller? {
        caller(linked: link, of: caller(of: peer))
    }

    func endedCaller(linked link: String, of identity: SpotCaller?) -> SpotCaller? {
        guard let identity, let caller = lock.withLock({ ended[link] }), caller.spot.id == identity.spot.id else { return nil }
        return caller
    }

    func caller(linked link: String, of identity: SpotCaller?) -> SpotCaller? {
        guard let identity, let caller = lock.withLock({ tokens[link] }), !caller.hasEnded, caller.spot.id == identity.spot.id else { return nil }
        return caller
    }
}
