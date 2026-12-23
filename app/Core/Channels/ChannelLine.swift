import Foundation

struct ChannelLine: Sendable {
    static let pingPause = Duration.seconds(50)
    private static let subscription = "gifts"
    private static let ping = "ping"
    private static let longestSend: TimeInterval = 20

    let channel: Channel
    let clock: RunClock

    func listen(ready: @escaping @Sendable () async -> Void, take: @escaping @Sendable (Gift) async -> Task<Bool, Never>) async throws {
        let socket = RelaySocket(url: try relay(), staysOpen: true)
        defer { socket.close() }
        try await socket.open()
        try await socket.signIn(signIn)
        let card = try channel.card()
        try await socket.send(RelayFrame.post(card))
        try await socket.send(RelayFrame.ask(Self.subscription, channel.filter))
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                while true {
                    try await clock.sleep(Self.pingPause, Self.pingPause / 10)
                    try await socket.send(Self.ping)
                }
            }
            group.addTask {
                while true {
                    switch try await socket.next() {
                    case .event(_, let event):
                        let taking = await take(Gift(event: event))
                        Task { if await taking.value { try await socket.send(RelayFrame.post(channel.taken(event.id))) } }
                    case .end: await ready()
                    case .answer(card.id, false, let words), .closed(_, let words): throw ServerFault.refused(words)
                    default: continue
                    }
                }
            }
            defer { group.cancelAll() }
            try await group.next()
        }
    }

    func publish(_ event: NostrEvent) async throws {
        do {
            try await NostrRelay(url: relay(), wait: Self.longestSend).publish(event, signedIn: signIn)
        } catch ServerFault.rejected(_, let words) {
            throw ChannelRefusal(words)
        }
    }

    private var signIn: RelaySignIn {
        RelaySignIn(key: channel.key)
    }

    private func relay() throws -> URL {
        guard let relay = channel.relay else { throw SpotError.fault("\(channel.server) is no address of a server.") }
        return relay
    }
}
