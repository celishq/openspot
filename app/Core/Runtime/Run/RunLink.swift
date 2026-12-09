import Foundation

public final class RunLink: @unchecked Sendable, Equatable {
    struct Request: Sendable {
        let isByPerson: Bool
        let install: InstallGrant?
        let chain: [String]
        let handler: String

        @MainActor init?(_ call: Call?) {
            guard let call else { return nil }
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
    private var reasonValue: String?
    private var fixValue: URL?
    private var groupValue: (id: pid_t, start: UInt64)?
    private var endedValue = false
    private var callValue: Call?
    private var requestValue: Request?
    private weak var processValue: ScriptProcess?
    private weak var runsValue: SpotRuns?

    init(spot: Spot, reason: String? = nil, keepsFix: Bool = false) {
        self.spot = spot
        self.keepsFix = keepsFix
        reasonValue = reason
    }

    public static func == (left: RunLink, right: RunLink) -> Bool {
        left === right
    }

    var reason: String? {
        get { lock.withLock { reasonValue } }
        set { lock.withLock { reasonValue = newValue } }
    }

    @MainActor
    var call: Call? {
        lock.withLock { callValue }
    }

    func attach(_ call: Call?, as request: Request?) {
        lock.withLock {
            callValue = call
            requestValue = request
        }
    }

    var request: Request? {
        lock.withLock { requestValue }
    }

    var install: InstallGrant? {
        lock.withLock { requestValue?.install }
    }

    var mayOpen: Bool {
        guard let request = lock.withLock({ requestValue }) else { return false }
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

    func end() {
        lock.withLock {
            endedValue = true
            callValue = nil
            requestValue = nil
        }
    }
}
