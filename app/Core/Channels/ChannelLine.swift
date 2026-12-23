import Foundation

struct ChannelLine: Sendable {
    static let pingPause = Duration.seconds(50)
    private static let subscription = "gifts"
    private static let ping = "ping"
    private static let longestSend = Duration.seconds(20)

    let channel: Channel
    let clock: RunClock

    func listen(ready: @escaping @Sendable () async -> Void, take: @escaping @Sendable (Gift) async -> Task<Bool, Never>) async throws {
        try await connected(staysOpen: true) { socket in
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
                            Task { if await taking.value { try await socket.send(RelayFrame.post(channel.drop(event.id))) } }
                        case .end: await ready()
                        case .answer(card.id, false, let words), .closed(_, let words): throw StoreFault.refused(words)
                        default: continue
                        }
                    }
                }
                defer { group.cancelAll() }
                try await group.next()
            }
        }
    }

    func publish(_ event: NostrEvent) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { try await send(event) }
            group.addTask {
                try await clock.sleep(Self.longestSend, nil)
                throw SpotError.fault("\(channel.server) didn't answer in time.")
            }
            defer { group.cancelAll() }
            try await group.next()
        }
    }

    private func send(_ event: NostrEvent) async throws {
        try await connected { socket in
            try await socket.send(RelayFrame.post(event))
            while true {
                guard case .answer(event.id, let isAccepted, let words) = try await socket.next() else { continue }
                guard isAccepted else { throw ChannelRefusal(words) }
                return
            }
        }
    }

    private func connected(staysOpen: Bool = false, _ work: (RelaySocket) async throws -> Void) async throws {
        guard let relay = channel.relay else { throw SpotError.fault("\(channel.server) is no address of a server.") }
        let socket = RelaySocket(url: relay, staysOpen: staysOpen)
        defer { socket.close() }
        try await socket.open()
        try await socket.signIn(RelaySignIn(key: channel.key))
        try await work(socket)
    }
}
