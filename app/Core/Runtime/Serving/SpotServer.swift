import Foundation

@MainActor
final class SpotServer {
    static let stoppedLimit = 100
    static let pendingLimit = 64

    let process: ScriptProcess?
    let caller: RunLink?
    private let links: RunLinks?
    private var isAway = false
    private let send: @Sendable (String) -> Void
    private var count = 0
    private(set) var newest = 0
    private var pending: [Int: AsyncThrowingStream<String, Error>.Continuation] = [:]
    private var lent: [Int: String] = [:]
    private var stopped: [Int] = []
    private var printing: Int?
    private var ended: [CheckedContinuation<Void, Never>] = []
    private var isOver = false

    init(process: ScriptProcess?, caller: RunLink? = nil, links: RunLinks? = nil, send: @escaping @Sendable (String) -> Void) {
        self.process = process
        self.caller = caller
        self.links = links
        self.send = send
    }

    nonisolated deinit {}

    func open(_ message: Message, for call: Call? = nil) -> (stream: AsyncThrowingStream<String, Error>, halt: () -> Void) {
        count += 1
        let id = count
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: String.self)
        pending[id] = continuation
        if pending.count > Self.pendingLimit, let oldest = pending.keys.min() { stop(oldest) }
        if let call { newest = max(newest, call.order) }
        let link = call.flatMap { call in caller.flatMap { links?.lend(call, within: $0) } }
        lent[id] = link
        send(message.block(id: id, link: link))
        return (stream, { [weak self] in self?.stop(id) })
    }

    func tell(_ message: Message) {
        count += 1
        send(message.block(id: count))
        stopped.append(count)
        dropOldStops()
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

    func end() {
        isOver = true
        let open = pending.values
        pending = [:]
        lent.values.forEach { links?.revoke($0) }
        lent = [:]
        open.forEach { $0.finish() }
        let waiting = ended
        ended = []
        waiting.forEach { $0.resume() }
    }

    func over() async {
        guard !isOver else { return }
        await withCheckedContinuation { ended.append($0) }
    }

    func stopProcess() {
        process?.stop()
    }

    func answer(_ frame: String) -> String? {
        let blocks = TextBlock.blocks(in: frame)
        let root = FrameRoot(blocks: blocks, kinds: BlockKind.all)
        let marks = CallMarks(blocks: blocks, root: root.index)
        let ends = marks.ends.compactMap(Int.init)
        if let start = marks.start.flatMap(Int.init) { printing = start }
        let target = ends.first ?? printing
        defer {
            for id in ends {
                close(id)
                stopped.removeAll { $0 == id }
                if printing == id { printing = nil }
            }
        }
        if root.isMark { return nil }
        guard let target else { return frame }
        pending[target]?.yield(frame)
        return nil
    }

    private func stop(_ id: Int) {
        guard pending[id] != nil else { return }
        stopped.append(id)
        dropOldStops()
        send(Message.stopEvent(id: id))
        close(id)
    }

    private func close(_ id: Int) {
        pending.removeValue(forKey: id)?.finish()
        if let link = lent.removeValue(forKey: id) { links?.revoke(link) }
    }

    private func dropOldStops() {
        if stopped.count > Self.stoppedLimit { stopped.removeFirst(stopped.count - Self.stoppedLimit) }
    }
}
