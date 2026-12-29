import Foundation
import Network
import Synchronization

final class LocalBlobServer: Sendable {
    static let broken = "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nzz\r\nbad\r\n"

    private let listener: NWListener
    private let answers: [String]
    private let count = Mutex(0)
    private let taken = Mutex(0)

    init(answers: [String]) throws {
        self.answers = answers
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] in self?.take($0) }
        listener.start(queue: .global())
    }

    static func answer(_ status: String, _ body: String, closes: Bool = true) -> String {
        "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\n\(closes ? "Connection: close\r\n" : "")\r\n\(body)"
    }

    var url: URL? {
        listener.port.flatMap { $0 == .any ? nil : URL(string: "http://127.0.0.1:\($0.rawValue)") }
    }

    var calls: Int {
        count.withLock { $0 }
    }

    var connections: Int {
        taken.withLock { $0 }
    }

    func stop() {
        listener.cancel()
    }

    private func take(_ connection: NWConnection) {
        taken.withLock { $0 += 1 }
        connection.start(queue: .global())
        read(connection, after: Data())
    }

    private func read(_ connection: NWConnection, after head: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isComplete, error in
            guard let self, error == nil, let data else { return connection.cancel() }
            let heard = head + data
            guard Self.isWhole(heard) else { return isComplete ? connection.cancel() : read(connection, after: heard) }
            let call = count.withLock { count in
                defer { count += 1 }
                return count
            }
            let answer = answers[min(call, answers.count - 1)]
            guard answer == Self.broken || answer.contains("Connection: close") else {
                connection.send(content: Data(answer.utf8), completion: .contentProcessed { [weak self] _ in self?.read(connection, after: Data()) })
                return
            }
            connection.send(content: Data(answer.utf8), isComplete: true, completion: .contentProcessed { _ in connection.cancel() })
        }
    }

    private static func isWhole(_ request: Data) -> Bool {
        guard let end = request.range(of: Data("\r\n\r\n".utf8)) else { return false }
        let head = String(decoding: request[..<end.lowerBound], as: UTF8.self).lowercased()
        let length = head.components(separatedBy: "\r\n").first { $0.hasPrefix("content-length:") }.flatMap { Int($0.dropFirst(15).trimmingCharacters(in: .whitespaces)) } ?? 0
        return request.count - end.upperBound >= length
    }
}
