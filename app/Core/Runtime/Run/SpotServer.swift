import Foundation

@MainActor
final class SpotServer {
    static let stoppedLimit = 100

    let process: ScriptProcess?
    let caller: SpotCaller?
    var isAway = false
    private let send: @Sendable (String) -> Void
    private var count = 0
    private var pending: [Int: AsyncThrowingStream<String, Error>.Continuation] = [:]
    private var stopped: [Int] = []
    private var printing: Int?
    private var ended: [CheckedContinuation<Void, Never>] = []
    private var isOver = false

    init(process: ScriptProcess?, caller: SpotCaller? = nil, send: @escaping @Sendable (String) -> Void) {
        self.process = process
        self.caller = caller
        self.send = send
    }

    nonisolated deinit {}

    func open(_ message: Message) -> (stream: AsyncThrowingStream<String, Error>, halt: () -> Void) {
        count += 1
        let id = count
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: String.self)
        pending[id] = continuation
        send(message.block(id: id))
        return (stream, { [weak self] in self?.stop(id) })
    }

    func tell(_ message: Message) {
        count += 1
        send(message.block(id: count))
        stopped.append(count)
        dropOldStops()
    }

    func end() {
        isOver = true
        let open = pending.values
        pending = [:]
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
        let marks = TextBlock.blocks(in: frame).filter(RootKey.isMark)
        let root = FrameRoot(text: frame)
        let start = (marks.lazy.compactMap { $0.value(RootKey.call) }.first ?? root.block?.value(RootKey.call)).flatMap(Int.init)
        let ends = (marks.compactMap { $0.value(RootKey.end) } + [root.end].compactMap { $0 }).compactMap(Int.init)
        let isMark = root.isMark
        if let start { printing = start }
        let target = ends.first ?? printing
        defer {
            for id in ends {
                pending.removeValue(forKey: id)?.finish()
                stopped.removeAll { $0 == id }
                if printing == id { printing = nil }
            }
        }
        if isMark { return nil }
        guard let target else { return frame }
        pending[target]?.yield(frame)
        return nil
    }

    private func stop(_ id: Int) {
        guard let continuation = pending.removeValue(forKey: id) else { return }
        stopped.append(id)
        dropOldStops()
        send(Message.stopEvent(id: id))
        continuation.finish()
    }

    private func dropOldStops() {
        if stopped.count > Self.stoppedLimit { stopped.removeFirst(stopped.count - Self.stoppedLimit) }
    }
}
