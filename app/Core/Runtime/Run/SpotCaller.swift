import Foundation

public final class SpotCaller: @unchecked Sendable, Equatable {
    struct Request: Sendable {
        let isByPerson: Bool
        let install: InstallGrant?
        let chain: [String]

        @MainActor init?(_ call: OpenCall?) {
            guard let request = call?.request else { return nil }
            isByPerson = request.isByPerson
            install = request.install
            chain = request.chain
        }
    }

    public let spot: Spot
    let link = UUID().uuidString
    let keepsFix: Bool
    private let lock = NSLock()
    private var reasonValue: String?
    private var fixValue: URL?
    private var channelValue: RunChannel?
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

    var install: InstallGrant? {
        lock.withLock { requestValue?.install }
    }

    var mayOpen: Bool {
        guard let request = lock.withLock({ requestValue }) else { return false }
        return request.isByPerson || request.install == .open
    }

    var isByPerson: Bool {
        lock.withLock { requestValue?.isByPerson } ?? false
    }

    var chain: [String] {
        lock.withLock { requestValue?.chain } ?? []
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

    func channel(serving api: CommandAPI) -> RunChannel? {
        lock.withLock {
            guard !endedValue else { return nil }
            if let channelValue { return channelValue }
            channelValue = RunChannel { [self] in CommandSocket.serve($0, caller: self, api) }
            return channelValue
        }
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
        let channel = lock.withLock {
            endedValue = true
            callValue = nil
            requestValue = nil
            defer { channelValue = nil }
            return channelValue
        }
        channel?.close()
    }
}
