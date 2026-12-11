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
        let answer = try await talk(RelayFrame.post(event), into: RelayFrame?.none) { kept, frame in
            guard case .answer(event.id, _, _) = frame else { return false }
            kept = frame
            return true
        }
        if case .answer(_, false, let message) = answer { throw RelayFault.rejected(host: host, message: message) }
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
                throw RelayFault.refused("\(host) closed the request: \(message)")
            default:
                return false
            }
        }
    }

    private func talk<Value: Sendable>(
        _ text: String, signedIn: RelaySignIn? = nil, into start: Value, until take: @escaping @Sendable (inout Value, RelayFrame) throws -> Bool
    ) async throws -> Value {
        let session = URLSession(configuration: .ephemeral)
        let socket = session.webSocketTask(with: url)
        socket.resume()
        defer {
            socket.cancel(with: .normalClosure, reason: nil)
            session.invalidateAndCancel()
        }
        let (wait, host, relay) = (wait, host, url)
        return try await reached {
            try await withThrowingTaskGroup(of: Value.self) { group in
                group.addTask {
                    let next = { () async throws -> RelayFrame in
                        while true {
                            let message = try await socket.receive()
                            let text: String? = switch message {
                            case .string(let text): text
                            case .data(let data): String(data: data, encoding: .utf8)
                            @unknown default: nil
                            }
                            if let frame = text.flatMap(RelayFrame.init(text:)) { return frame }
                        }
                    }
                    if let signedIn {
                        var challenge: String?
                        while challenge == nil { if case .challenge(let given) = try await next() { challenge = given } }
                        let event = try signedIn.event(answering: challenge ?? "", of: relay)
                        try await socket.send(.string(RelayFrame.signIn(event)))
                        while true {
                            guard case .answer(event.id, let isAccepted, let message) = try await next() else { continue }
                            guard isAccepted else { throw RelayFault.refused("\(host) refused your sign-in: \(message)") }
                            break
                        }
                    }
                    try await socket.send(.string(text))
                    var value = start
                    while true {
                        if try take(&value, try await next()) { return value }
                    }
                }
                group.addTask {
                    try await Task.sleep(for: .seconds(wait))
                    socket.cancel(with: .goingAway, reason: nil)
                    throw RelayFault.unreachable("\(host) did not answer in \(Int(wait)) seconds.")
                }
                defer { group.cancelAll() }
                guard let value = try await group.next() else { throw RelayFault.unreachable("\(host) gave no answer.") }
                return value
            }
        }
    }

    private func reached<Value>(_ work: () async throws -> Value) async throws -> Value {
        do {
            return try await work()
        } catch let error as SpotError {
            throw error
        } catch let error as RelayFault {
            throw error
        } catch {
            throw RelayFault.unreachable("\(host) cannot be reached: \(error.localizedDescription)")
        }
    }
}
