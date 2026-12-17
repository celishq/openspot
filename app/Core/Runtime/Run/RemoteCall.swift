import Foundation

struct RemoteCall: Sendable {
    private struct Refusal: Decodable {
        let error: String
    }

    let spot: Spot
    let address: SpotAddress
    let message: Message

    init?(spot: Spot, message: Message) {
        guard let address = spot.address else { return nil }
        self.spot = spot
        self.address = address
        self.message = message
    }

    var refusal: UseRefusal? {
        Fetch.use.flatMap { spot.uses.contains(.network) ? nil : UseRefusal(spot: spot, call: $0) }
    }

    func frame(through fetch: Fetch, in session: URLSession, limit: TimeInterval) async throws -> String {
        if let refusal { throw SpotError.failed(1, refusal.lines.trimmingCharacters(in: .newlines)) }
        let timed = Fetch(configuration: fetch.configuration, wait: limit)
        switch await timed.answer(address.url.absoluteString, method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: message.body, in: session, limit: Fetch.mostLimit) {
        case .answered(200, _, _, let body):
            return body
        case .answered(let status, _, _, let body):
            let why = (try? JSONDecoder().decode(Refusal.self, from: Data(body.utf8)))?.error ?? ""
            throw SpotError.failed(1, why.isEmpty ? "\(address.host) answered \(status)." : why)
        case .failed(_, let why):
            throw SpotError.failed(1, why)
        }
    }
}
