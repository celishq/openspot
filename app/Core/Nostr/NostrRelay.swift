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
        let answer = try await talk(RelayFrame.post(event), signedIn: signedIn, into: RelayFrame?.none) { kept, frame in
            guard case .answer(event.id, _, _) = frame else { return false }
            kept = frame
            return true
        }
        if case .answer(_, false, let message) = answer { throw ServerFault.rejected(host: host, message: message) }
    }

    public func events(_ filter: RelayFilter, signedIn: RelaySignIn?) async throws -> [NostrEvent] {
        let subscription = String(UUID().uuidString.prefix(8))
        let host = host
        return try await talk(RelayFrame.ask(subscription, filter), signedIn: signedIn, into: [NostrEvent]()) { events, frame in
            switch frame {
            case .event(subscription, let event):
                if event.isAuthentic, filter.matches(event) { events.append(event) }
                return false
            case .end(subscription):
                return true
            case .closed(subscription, let message):
                throw ServerFault.refused("\(host) closed the request: \(message)")
            default:
                return false
            }
        }
    }

    private func talk<Value: Sendable>(
        _ text: String, signedIn: RelaySignIn? = nil, into start: Value, until take: @escaping @Sendable (inout Value, RelayFrame) throws -> Bool
    ) async throws -> Value {
        let socket = RelaySocket(url: url)
        defer { socket.close() }
        let (wait, host) = (wait, host)
        return try await reached {
            try await withThrowingTaskGroup(of: Value.self) { group in
                group.addTask {
                    try await socket.open()
                    if let signedIn { try await socket.signIn(signedIn) }
                    try await socket.send(text)
                    var value = start
                    while true {
                        if try take(&value, try await socket.next()) { return value }
                    }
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
