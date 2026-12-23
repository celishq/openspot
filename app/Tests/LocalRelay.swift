import Foundation
import Network
import Synchronization

final class LocalRelay: Sendable {
    private struct State {
        var open = 0
        var opened = 0
        var heard: [String] = []
        var connections: [NWConnection] = []
    }

    private let listener: NWListener
    private let state = Mutex(State())
    private let answers: @Sendable (String) -> [String]

    init(greeting: [String] = [], port: NWEndpoint.Port = .any, answers: @escaping @Sendable (String) -> [String]) throws {
        self.answers = answers
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: port)
        parameters.allowLocalEndpointReuse = true
        parameters.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] in self?.take($0, greeting: greeting) }
        listener.start(queue: .global())
    }

    var url: URL? {
        listener.port.flatMap { $0 == .any ? nil : URL(string: "ws://127.0.0.1:\($0.rawValue)") }
    }

    var open: Int {
        state.withLock { $0.open }
    }

    var opened: Int {
        state.withLock { $0.opened }
    }

    var heard: [String] {
        state.withLock { $0.heard }
    }

    func stop() {
        listener.cancel()
        state.withLock { $0.connections }.forEach { $0.cancel() }
    }

    private func take(_ connection: NWConnection, greeting: [String]) {
        state.withLock {
            $0.open += 1
            $0.opened += 1
            $0.connections.append(connection)
        }
        connection.start(queue: .global())
        greeting.forEach { Self.send($0, on: connection) }
        read(connection)
    }

    private func read(_ connection: NWConnection) {
        connection.receiveMessage { [weak self] data, context, _, error in
            let metadata = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
            guard let self, error == nil, let data, metadata?.opcode == .text else {
                connection.cancel()
                self?.state.withLock { $0.open -= 1 }
                return
            }
            let text = String(decoding: data, as: UTF8.self)
            state.withLock { $0.heard.append(text) }
            answers(text).forEach { Self.send($0, on: connection) }
            read(connection)
        }
    }

    private static func send(_ text: String, on connection: NWConnection) {
        let context = NWConnection.ContentContext(identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        connection.send(content: Data(text.utf8), contentContext: context, completion: .idempotent)
    }
}
