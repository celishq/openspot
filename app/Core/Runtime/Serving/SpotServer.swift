import Foundation

@MainActor
final class SpotServer {
    static let pendingLimit = 64
    static let unanswered = SpotError.fault("It stopped serving before it answered.")

    let callLink: CallLink?
    private let links: CallLinks?
    private var isAway = false
    private let send: @Sendable (String) -> Void
    private var count = 0
    private(set) var newest = 0
    private var pending: [Int: AsyncThrowingStream<String, Error>.Continuation] = [:]
    private var lent: [Int: String] = [:]
    private var ended: [CheckedContinuation<Void, Never>] = []
    private(set) var isOver = false

    init(callLink: CallLink? = nil, links: CallLinks? = nil, send: @escaping @Sendable (String) -> Void) {
        self.callLink = callLink
        self.links = links
        self.send = send
    }

    nonisolated deinit {}

    func open(_ message: Message, for call: Call? = nil) -> (stream: AsyncThrowingStream<String, Error>, cancel: () -> Void) {
        count += 1
        let id = count
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: String.self)
        pending[id] = continuation
        if pending.count > Self.pendingLimit, let oldest = pending.keys.min() { cancel(oldest) }
        if let call { newest = max(newest, call.order) }
        let link = call.flatMap { call in callLink.flatMap { links?.lend(call, within: $0) } }
        lent[id] = link
        send(message.block(id: id, token: link))
        return (stream, { [weak self] in self?.cancel(id) })
    }

    func tell(_ message: Message) {
        count += 1
        send(message.block(id: count))
    }

    func settle(isWanted: Bool) {
        guard !isWanted else {
            isAway = false
            return
        }
        guard !isAway else { return }
        isAway = true
        tell(ShowEvent.event(EventName.panelAway, value: nil).message())
    }

    func end(failing error: Error = SpotServer.unanswered) {
        isOver = true
        let open = pending.values
        pending = [:]
        lent.values.forEach { links?.revoke($0) }
        lent = [:]
        open.forEach { $0.finish(throwing: error) }
        let waiting = ended
        ended = []
        waiting.forEach { $0.resume() }
    }

    func over() async {
        guard !isOver else { return }
        await withCheckedContinuation { ended.append($0) }
    }

    func isOpen(_ id: Int) -> Bool {
        pending[id] != nil
    }

    func route(_ frame: String, marks: CallMarks, isMark: Bool, owner: inout CallOwner) -> (taker: CallOwner.Taker, ended: [Int]) {
        let (taker, ended) = owner.take(marks) { isOpen($0) }
        if case .served(let id) = taker, !isMark { yield(frame, to: id) }
        for id in ended where id != CallOwner.first { close(id) }
        return (taker, ended)
    }

    func yield(_ frame: String, to id: Int) {
        pending[id]?.yield(frame)
    }

    private func cancel(_ id: Int) {
        guard pending[id] != nil else { return }
        send(Message.stopBlock(id: id))
        close(id)
    }

    func close(_ id: Int) {
        pending.removeValue(forKey: id)?.finish()
        if let link = lent.removeValue(forKey: id) { links?.revoke(link) }
    }
}
