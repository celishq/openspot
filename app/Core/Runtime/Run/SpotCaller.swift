import Foundation

public final class SpotCaller: @unchecked Sendable, Equatable {
    struct Request: Sendable {
        let isByPerson: Bool
        let install: InstallGrant?
        let chain: [String]
        let message: Message
        let pipe: CallPipe?

        var handler: String {
            message.handler
        }

        init(isByPerson: Bool, message: Message) {
            self.isByPerson = isByPerson
            self.message = message
            install = nil
            chain = []
            pipe = nil
        }

        @MainActor init?(_ call: OpenCall?, sending message: Message? = nil) {
            guard let request = call?.request else { return nil }
            isByPerson = request.isByPerson
            install = request.install
            chain = request.chain
            self.message = message ?? request.message
            pipe = request.pipe
        }
    }

    public let spot: Spot
    let keepsFix: Bool
    private let lock = NSLock()
    private var reasonValue: String?
    private var fixValue: URL?
    private var groupValue: (id: pid_t, start: UInt64)?
    private var endedValue = false
    private var callValue: OpenCall?
    private var requestValue: Request?
    private weak var processValue: ScriptProcess?

    init(spot: Spot, reason: String? = nil, keepsFix: Bool = false) {
        self.spot = spot
        self.keepsFix = keepsFix
        reasonValue = reason
    }

    public static func == (left: SpotCaller, right: SpotCaller) -> Bool {
        left === right
    }

    var reason: String? {
        get { lock.withLock { reasonValue } }
        set { lock.withLock { reasonValue = newValue } }
    }

    @MainActor
    var call: OpenCall? {
        lock.withLock { callValue }
    }

    func attach(_ call: OpenCall?, as request: Request?) {
        lock.withLock {
            callValue = call
            requestValue = request
        }
    }

    var request: Request? {
        lock.withLock { requestValue }
    }

    var given: [String] {
        request.map { spot.given(in: $0.message) } ?? []
    }

    var install: InstallGrant? {
        lock.withLock { requestValue?.install }
    }

    var mayOpen: Bool {
        guard let request = lock.withLock({ requestValue }) else { return false }
        return request.isByPerson || request.install == .open
    }

    var isPressed: Bool {
        request.map { $0.isByPerson && $0.chain.isEmpty } ?? false
    }

    @MainActor
    func markPage() {
        call?.marks.insert(.page)
    }

    var group: (id: pid_t, start: UInt64)? {
        get { lock.withLock { groupValue } }
        set { lock.withLock { groupValue = newValue } }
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
