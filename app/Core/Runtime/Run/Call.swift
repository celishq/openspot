import Foundation

@MainActor
final class Call {
    let id: UUID
    var request: SpotRun.Request
    let made: ScriptCall
    let caller: SpotCaller
    let begin = Date()
    var frames: [String] = []
    var drawn: String?
    var hasAnswer = false
    var answered: TimeInterval?
    var marks: Set<Mark> = []
    var lastHead: Frame?
    var pushed: Frame?
    var selected: String?
    var form = Frame.empty
    var refusal: SpotError?
    var onLimit: () -> Void = {}
    private(set) var isClosed = false
    private var clock: RunClock?
    private var limitLeft: TimeInterval?
    private var limitEnd: Date?
    private var limitTurn = 0
    private var holds = 0

    enum Mark {
        case picture
        case page
        case closed
    }

    var keepsPanel: Bool {
        !marks.isEmpty
    }

    init(_ request: SpotRun.Request, id: UUID, caller: SpotCaller, started: Date) {
        self.id = id
        self.request = request
        self.caller = caller
        let isAct = switch request.purpose {
        case .act, .form: true
        case .ask, .reply: false
        }
        made = ScriptCall(handler: request.handler, isAct: isAct, key: request.key, started: started)
    }

    var isAsk: Bool {
        if case .ask(let ask) = request.purpose { return !ask.isAnswer }
        return false
    }

    var isRead: Bool {
        switch request.purpose {
        case .ask: true
        case .reply(let reply): reply.isFirst
        case .act, .form: false
        }
    }

    var holdsLimitInRun: Bool {
        if case .reply = request.purpose { return false }
        return true
    }

    var patches: Bool {
        if case .reply = request.purpose { return false }
        return true
    }

    func arm(_ limit: TimeInterval?, clock: RunClock) {
        self.clock = clock
        limitTurn += 1
        limitLeft = limit
        if holds == 0 { runLimit() }
    }

    func heard() {
        limitLeft = nil
        limitTurn += 1
    }

    func holdLimit() {
        holds += 1
        guard holds == 1, let left = limitLeft, let clock else { return }
        limitTurn += 1
        limitLeft = limitEnd.map { max(0, $0.timeIntervalSince(clock.now())) } ?? left
    }

    func releaseLimit() {
        holds = max(0, holds - 1)
        if holds == 0 { runLimit() }
    }

    private func runLimit() {
        guard let clock, let left = limitLeft, !isClosed else { return }
        let turn = limitTurn
        limitEnd = clock.now().addingTimeInterval(left)
        clock.after(left) { [weak self] in
            Task { @MainActor in self?.expire(turn) }
        }
    }

    private func expire(_ turn: Int) {
        guard turn == limitTurn, holds == 0, limitLeft != nil, !isClosed else { return }
        limitLeft = nil
        onLimit()
    }

    func close(in callers: SpotCallers) {
        guard !isClosed else { return }
        isClosed = true
        heard()
        onLimit = {}
        callers.revoke(caller)
    }

    func outcome(_ end: ScriptCall.End) -> CallOutcome {
        let seconds = Date().timeIntervalSince(begin)
        var outcome = CallOutcome(seconds: seconds)
        if case .failed(let error) = end { outcome.failure = StatsLog.Failure(error) }
        if case .ask(.show) = request.purpose { outcome.reason = request.event?.name }
        if case .ask = request.purpose, case .ended = end { outcome.answered = answered ?? seconds }
        return outcome
    }

    nonisolated deinit {}
}
