import Foundation

public final class SpotCaller: @unchecked Sendable, Equatable {
    struct Request: Sendable {
        let isByPerson: Bool
        let install: InstallGrant?
        let chain: [String]
        let handler: String

        @MainActor init(_ request: SpotRun.Request) {
            isByPerson = request.isByPerson
            install = request.install
            chain = request.chain
            handler = request.handler
        }
    }

    public let spot: Spot
    let link = UUID().uuidString
    let call: UUID?
    let reason: String?
    let request: Request?
    let keepsFix: Bool
    private let lock = NSLock()
    private var fixValue: URL?
    private var channelValue: RunChannel?
    private var endedValue = false

    init(spot: Spot, call: UUID? = nil, reason: String? = nil, request: Request? = nil, keepsFix: Bool = false) {
        self.spot = spot
        self.call = call
        self.reason = reason
        self.request = request
        self.keepsFix = keepsFix
    }

    public static func == (left: SpotCaller, right: SpotCaller) -> Bool {
        left === right
    }

    var install: InstallGrant? {
        request?.install
    }

    var mayOpen: Bool {
        guard let request else { return false }
        return request.isByPerson || request.install == .open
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
            defer { channelValue = nil }
            return channelValue
        }
        channel?.close()
    }
}
