import Foundation
import Observation

@MainActor
@Observable
public final class Call: Identifiable {
    public enum End: Sendable {
        case ended
        case failed(Error)
        case stopped
    }

    enum Mark {
        case picture
        case page
    }

    public let id = UUID()
    public private(set) var status: CallStatus?
    public private(set) var isStopped = false
    @ObservationIgnored var message: Message
    @ObservationIgnored let key: String
    @ObservationIgnored let limit: TimeInterval?
    @ObservationIgnored let event: ShowEvent?
    @ObservationIgnored let purpose: SpotRun.Purpose
    @ObservationIgnored let chain: [String]
    @ObservationIgnored let isPressed: Bool
    @ObservationIgnored let install: InstallGrant?
    @ObservationIgnored var isPreviewed = false
    @ObservationIgnored public internal(set) var started = Date()
    @ObservationIgnored let begin = Date()
    @ObservationIgnored var halt: () -> Void = {}
    @ObservationIgnored private(set) var heard = 0
    @ObservationIgnored public internal(set) var title = ""
    @ObservationIgnored public internal(set) var process: ScriptProcess?
    @ObservationIgnored public private(set) var isEnded = false
    @ObservationIgnored var frames: [String] = []
    @ObservationIgnored var drawn: String?
    @ObservationIgnored var hasAnswer = false
    @ObservationIgnored var answered: TimeInterval?
    @ObservationIgnored var marks: Set<Mark> = []
    @ObservationIgnored var lastHead: Frame?
    @ObservationIgnored var pushed: Frame?
    @ObservationIgnored var selected: String?
    @ObservationIgnored var form = Frame.empty
    @ObservationIgnored var refusal: SpotError?
    @ObservationIgnored var hasServed = false
    @ObservationIgnored var order = 0

    init(message: Message, key: String, limit: TimeInterval? = nil, event: ShowEvent? = nil, purpose: SpotRun.Purpose, chain: [String] = [], isPressed: Bool = true, install: InstallGrant? = nil) {
        self.message = message
        self.key = key
        self.limit = limit
        self.event = event
        self.purpose = purpose
        self.chain = chain
        self.isPressed = isPressed
        self.install = install
    }

    nonisolated deinit {}

    public var handler: String {
        message.handler
    }

    public var isAct: Bool {
        if case .ask = purpose { return false }
        return true
    }

    public var isRunning: Bool {
        !isEnded
    }

    public var isLive: Bool {
        process != nil
    }

    var isByPerson: Bool {
        isAct && isPressed
    }

    var keepsPanel: Bool {
        !marks.isEmpty
    }

    func take(_ output: Frame) {
        heard += 1
        guard !output.isPicture else { return }
        let next = output.root.map(CallStatus.init)
        if next != status { status = next }
    }

    func stop() {
        guard !isStopped else { return }
        isStopped = true
        halt()
    }

    func end() {
        isEnded = true
    }

    func outcome(_ end: End) -> CallOutcome {
        let seconds = Date().timeIntervalSince(begin)
        var outcome = CallOutcome(seconds: seconds)
        if case .failed(let error) = end { outcome.failure = StatsLog.Failure(error) }
        if case .ask(.show) = purpose { outcome.reason = event?.name }
        if case .ask = purpose, case .ended = end { outcome.answered = answered ?? seconds }
        return outcome
    }
}
