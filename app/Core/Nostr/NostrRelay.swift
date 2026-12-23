import Foundation

public struct NostrRelay: Relay {
    public let url: URL
    let wait: TimeInterval

    public init(url: URL, wait: TimeInterval = 30) {
        self.url = url
        self.wait = wait
    }

    private var host: String {
        url.host() ?? url.absoluteString
    }

    public func publish(_ event: NostrEvent) async throws {
        try await publish(event, signedIn: nil)
    }

    func publish(_ event: NostrEvent, signedIn: RelaySignIn?) async throws {
        let host = host
        try await talk(signedIn: signedIn) { try await Self.post(event, on: $0, of: host) }
    }

    public func events(_ filter: RelayFilter, signedIn: RelaySignIn?) async throws -> [NostrEvent] {
        let host = host
        return try await talk(signedIn: signedIn) { try await Self.ask(filter, on: $0, of: host) }
    }

    public func publish(signedIn: RelaySignIn, after filter: RelayFilter, _ event: @escaping @Sendable ([NostrEvent]) throws -> NostrEvent) async throws {
        let host = host
        try await talk(signedIn: signedIn) { socket in
            try await Self.post(event(Self.ask(filter, on: socket, of: host)), on: socket, of: host)
        }
    }

    private static func post(_ event: NostrEvent, on socket: RelaySocket, of host: String) async throws {
        try await socket.send(RelayFrame.post(event))
        while true {
            guard case .answer(event.id, let isAccepted, let message) = try await socket.next() else { continue }
            guard isAccepted else { throw ServerFault.rejected(host: host, message: message) }
            return
        }
    }

    private static func ask(_ filter: RelayFilter, on socket: RelaySocket, of host: String) async throws -> [NostrEvent] {
        let subscription = String(UUID().uuidString.prefix(8))
        try await socket.send(RelayFrame.ask(subscription, filter))
        var events: [NostrEvent] = []
        while true {
            switch try await socket.next() {
            case .event(subscription, let event):
                if event.isAuthentic, filter.matches(event) { events.append(event) }
            case .end(subscription):
                return events
            case .closed(subscription, let message):
                throw ServerFault.refused("\(host) closed the request: \(message)")
            default:
                continue
            }
        }
    }

    private func talk<Value: Sendable>(signedIn: RelaySignIn?, _ work: @escaping @Sendable (RelaySocket) async throws -> Value) async throws -> Value {
        let socket = RelaySocket(url: url)
        defer { socket.close() }
        let (wait, host) = (wait, host)
        return try await reached {
            try await withThrowingTaskGroup(of: Value.self) { group in
                group.addTask {
                    try await socket.open()
                    if let signedIn { try await socket.signIn(signedIn) }
                    return try await work(socket)
                }
                group.addTask {
                    try await Task.sleep(for: .seconds(wait))
                    socket.close()
                    throw ServerFault.unreachable("\(host) did not answer in \(Int(wait)) seconds.")
                }
                defer { group.cancelAll() }
                guard let value = try await group.next() else { throw ServerFault.unreachable("\(host) gave no answer.") }
                return value
            }
        }
    }

    private func reached<Value>(_ work: () async throws -> Value) async throws -> Value {
        do {
            return try await work()
        } catch let error as SpotError {
            throw error
        } catch let error as ServerFault {
            throw error
        } catch {
            throw ServerFault.unreachable("\(host) cannot be reached: \(error.localizedDescription)")
        }
    }
}
