import Foundation
import Network

struct RelaySocket: Sendable {
    struct Fault: LocalizedError {
        let errorDescription: String?

        init(_ words: String) {
            errorDescription = words
        }

        init(_ error: NWError) {
            switch error {
            case .posix(let code): self.init(String(cString: strerror(code.rawValue)) + ".")
            case .dns: self.init("Its address was not found.")
            case .tls: self.init("Its connection is not secure.")
            default: self.init(error.localizedDescription)
            }
        }
    }

    private static let mostBytes = 1 << 20

    private let url: URL
    private let connection: NWConnection

    init(url: URL, staysOpen: Bool = false) {
        self.url = url
        let options = NWProtocolWebSocket.Options()
        options.autoReplyPing = true
        options.maximumMessageSize = Self.mostBytes
        let parameters: NWParameters = url.scheme == "ws" ? .tcp : .tls
        if staysOpen, let tcp = parameters.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options {
            tcp.enableKeepalive = true
            tcp.keepaliveIdle = 60
            tcp.keepaliveInterval = 15
            tcp.keepaliveCount = 3
        }
        parameters.defaultProtocolStack.applicationProtocols.insert(options, at: 0)
        connection = NWConnection(to: .url(url), using: parameters)
    }

    func open() async throws {
        let (states, feed) = AsyncStream.makeStream(of: NWConnection.State.self)
        connection.stateUpdateHandler = { feed.yield($0) }
        defer { connection.stateUpdateHandler = nil }
        connection.start(queue: .global(qos: .utility))
        for await state in states {
            switch state {
            case .ready: return
            case .waiting(let error), .failed(let error): throw Fault(error)
            case .cancelled: throw CancellationError()
            default: continue
            }
        }
        throw CancellationError()
    }

    func send(_ text: String) async throws {
        let context = NWConnection.ContentContext(identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        try await closing {
            try await withCheckedThrowingContinuation { (sent: CheckedContinuation<Void, Error>) in
                connection.send(content: Data(text.utf8), contentContext: context, completion: .contentProcessed { error in
                    if let error { sent.resume(throwing: Fault(error)) } else { sent.resume() }
                })
            }
        }
    }

    func next() async throws -> RelayFrame {
        while true {
            if let frame = RelayFrame(text: try await receive()) { return frame }
        }
    }

    func signIn(_ account: RelaySignIn) async throws {
        while true {
            guard case .challenge(let challenge) = try await next() else { continue }
            let event = try account.event(answering: challenge, of: url)
            try await send(RelayFrame.signIn(event))
            while true {
                guard case .answer(event.id, let isAccepted, let message) = try await next() else { continue }
                guard isAccepted else { throw ServerFault.refused("\(url.host() ?? url.absoluteString) refused your sign-in: \(message)") }
                return
            }
        }
    }

    private func receive() async throws -> String {
        try await closing {
            try await withCheckedThrowingContinuation { (received: CheckedContinuation<String, Error>) in
                connection.receiveMessage { data, context, _, error in
                    if let error { return received.resume(throwing: Fault(error)) }
                    let metadata = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
                    guard let metadata, metadata.opcode != .close else { return received.resume(throwing: Fault("It closed the connection.")) }
                    received.resume(returning: String(decoding: data ?? Data(), as: UTF8.self))
                }
            }
        }
    }

    func close() {
        connection.cancel()
    }

    private func closing<Value: Sendable>(_ work: () async throws -> Value) async throws -> Value {
        try await withTaskCancellationHandler(operation: work) { close() }
    }
}
