import Foundation

struct ChannelLine: Sendable {
    private static let pingPause = Duration.seconds(50)
    private static let longestPong = Duration.seconds(10)
    private static let subscription = "gifts"
    private static let longestSend: TimeInterval = 20

    let channel: Channel
    let clock: RunClock

    func listen(
        ready: @escaping @Sendable (RelaySocket) async -> Void, take: @escaping @Sendable (Gift) async -> Task<Bool, Never>,
        ended: @escaping @Sendable (_ event: String, ChannelRefusal?) async -> Void
    ) async throws {
        let socket = RelaySocket(url: try relay())
        defer { socket.close() }
        try await socket.open()
        let (pongs, heard) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { try await stayAlive(socket, pongs: pongs) }
            group.addTask {
                try await socket.signIn(signIn)
                let card = try channel.card()
                try await socket.send(RelayFrame.post(card))
                try await socket.send(RelayFrame.ask(Self.subscription, channel.filter))
                while true {
                    switch try await socket.next() {
                    case .event(_, let event):
                        let taking = await take(Gift(event: event))
                        Task { if await taking.value { try await socket.send(RelayFrame.post(channel.taken(event.id))) } }
                    case .end: await ready(socket)
                    case .answer(card.id, false, let words), .closed(_, let words): throw ServerFault.refused(words)
                    case .answer(let event, let isAccepted, let words): await ended(event, isAccepted ? nil : ChannelRefusal(words))
                    case .pong: heard.yield()
                    case .challenge: continue
                    }
                }
            }
            defer { group.cancelAll() }
            try await group.next()
        }
    }

    private func stayAlive(_ socket: RelaySocket, pongs: AsyncStream<Void>) async throws {
        while true {
            try await clock.sleep(Self.pingPause, Self.pingPause / 10)
            try await socket.send(RelayFrame.ping)
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask {
                    try await clock.sleep(Self.longestPong, nil)
                    throw ServerFault.unreachable("\(channel.server) answers no ping.")
                }
                group.addTask { for await _ in pongs { return } }
                defer { group.cancelAll() }
                try await group.next()
            }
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
