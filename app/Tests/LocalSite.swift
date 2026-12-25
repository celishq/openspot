import Foundation
import Network
import Synchronization

final class LocalSite: Sendable {
    private static let closes = "\r\nconnection: close\r\n"

    private let listener: NWListener
    private let heads = Mutex<[String]>([])

    init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            connection.start(queue: .global())
            self?.read(connection, after: Data())
        }
        listener.start(queue: .global())
    }

    var port: UInt16? {
        listener.port.flatMap { $0 == .any ? nil : $0.rawValue }
    }

    var requests: [String] {
        heads.withLock { $0 }
    }

    func stop() {
        listener.cancel()
    }

    private func read(_ connection: NWConnection, after kept: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, _, error in
            guard let self, error == nil, let data else { return connection.cancel() }
            var heard = kept + data
            guard let end = heard.range(of: Data("\r\n\r\n".utf8)) else { return read(connection, after: heard) }
            let head = String(decoding: heard[..<end.upperBound], as: UTF8.self)
            heads.withLock { $0.append(head) }
            heard = Data(heard[end.upperBound...])
            let isLast = head.lowercased().contains(Self.closes)
            connection.send(content: Data("HTTP/1.1 200 OK\r\nContent-Length: 3\r\n\r\nok\n".utf8), completion: .contentProcessed { [weak self] _ in
                if isLast { connection.cancel() } else { self?.read(connection, after: heard) }
            })
        }
    }
}
