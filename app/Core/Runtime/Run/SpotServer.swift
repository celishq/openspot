import Foundation

@MainActor
final class SpotServer {
    static let version = "\(Manifest.protocolMajor).0"
    static let openLimit = 64
    static let unanswered = SpotError.fault("It stopped serving before it answered.")

    private let send: @Sendable (String) -> Void
    private var count = 0
    private var open: [Int: Call] = [:]
    private var isAway = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private(set) var hasEnded = false

    init(send: @escaping @Sendable (String) -> Void) {
        self.send = send
        send("serve=\(Self.version)\n\n")
    }

    nonisolated deinit {}

    func open(_ call: Call, message: Message) -> (number: Int, evicted: Call?) {
        count += 1
        open[count] = call
        send(message.block(id: count, token: call.caller.link))
        guard open.count > Self.openLimit, let oldest = open.keys.min() else { return (count, nil) }
        return (count, stop(oldest))
    }

    func call(_ number: Int) -> Call? {
        open[number]
    }

    func number(of call: Call) -> Int? {
        open.first { $0.value === call }?.key
    }

    func close(_ number: Int) -> Call? {
        open.removeValue(forKey: number)
    }

    @discardableResult
    func stop(_ number: Int) -> Call? {
        guard let call = open.removeValue(forKey: number) else { return nil }
        send("stop=\(number)\n\n")
        return call
    }

    func tell(_ message: Message) {
        send(message.eventBlock())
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

    func end() -> [Call] {
        hasEnded = true
        let left = open.sorted { $0.key < $1.key }.map(\.value)
        open = [:]
        let ended = waiting
        waiting = []
        ended.forEach { $0.resume() }
        return left
    }

    func over() async {
        guard !hasEnded else { return }
        await withCheckedContinuation { waiting.append($0) }
    }
}
