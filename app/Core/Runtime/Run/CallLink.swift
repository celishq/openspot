import Foundation

public final class CallLink: @unchecked Sendable, Equatable {
    struct Request: Sendable {
        var reason: String?
        var isByPerson = false
        var install: InstallGrant?
        var chain: [String] = []
        var handler = ""

        init(reason: String? = nil) {
            self.reason = reason
        }

        @MainActor init(_ call: Call) {
            reason = call.event?.name
            isByPerson = call.isByPerson
            install = call.install
            chain = call.chain
            handler = call.handler
        }
    }

    public let spot: Spot
    let token = UUID().uuidString
    let keepsFix: Bool
    private let lock = NSLock()
    private var fixValue: URL?
    private var groupValue: (id: pid_t, start: UInt64)?
    private var endedValue = false
    private var callValue: Call?
    private var requestValue: Request
    private weak var processValue: ScriptProcess?
    private weak var runsValue: SpotRuns?

    init(spot: Spot, request: Request = Request(), keepsFix: Bool = false) {
        self.spot = spot
        self.keepsFix = keepsFix
        requestValue = request
    }

    public static func == (left: CallLink, right: CallLink) -> Bool {
        left === right
    }

    var reason: String? {
        lock.withLock { requestValue.reason }
    }

    @MainActor
    var call: Call? {
        lock.withLock { callValue }
    }

    func attach(_ call: Call?) {
        lock.withLock { callValue = call }
    }

    var request: Request {
        lock.withLock { requestValue }
    }

    var mayOpen: Bool {
        let request = request
        return request.isByPerson || request.install == .open
    }

    @MainActor
    func markPage() {
        call?.marks.insert(.page)
    }

    var group: (id: pid_t, start: UInt64)? {
        get { lock.withLock { groupValue } }
        set { lock.withLock { groupValue = newValue } }
    }

    var runs: SpotRuns? {
        get { lock.withLock { runsValue } }
        set { lock.withLock { runsValue = newValue } }
    }

    var process: ScriptProcess? {
        get { lock.withLock { processValue } }
        set { lock.withLock { processValue = newValue } }
    }

    func holdLimit() {
        process?.holdLimit()
    }

    func releaseLimit() {
        process?.releaseLimit()
    }

    var hasEnded: Bool {
        lock.withLock { endedValue }
    }

    func note(_ fix: URL?) {
        lock.withLock {
            guard !endedValue, keepsFix else { return }
            fixValue = fix
        }
    }

    func takeFix() -> URL? {
        lock.withLock {
            defer { fixValue = nil }
            return fixValue
        }
    }

    func endCall() {
        lock.withLock {
            callValue = nil
            requestValue = Request(reason: requestValue.reason)
        }
    }

    func end() {
        lock.withLock { endedValue = true }
        endCall()
    }
}
