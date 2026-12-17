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

    struct Exchange: Sendable {
        let line: String?
        let frame: Result<String, SpotError>
    }

    func frame(through fetch: Fetch, in session: URLSession, limit: TimeInterval) async throws -> String {
        try await exchange(through: fetch, in: session, limit: limit).frame.get()
    }

    func exchange(through fetch: Fetch, in session: URLSession, limit: TimeInterval) async -> Exchange {
        if let refusal { return Exchange(line: nil, frame: .failure(.failed(1, refusal.lines.trimmingCharacters(in: .newlines)))) }
        let timed = Fetch(configuration: fetch.configuration, wait: limit)
        let start = ContinuousClock.now
        let answer = await timed.answer(address.url.absoluteString, method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: message.body, in: session, limit: Fetch.mostLimit)
        let took = (ContinuousClock.now - start) / .seconds(1)
        let line = { (outcome: String) in "POST \(address.url.absoluteString) · \(outcome) · \(String(format: "%.2f", took)) s" }
        switch answer {
        case .answered(200, _, _, let body):
            return Exchange(line: line("200"), frame: .success(body))
        case .answered(let status, _, _, let body):
            let why = (try? JSONDecoder().decode(Refusal.self, from: Data(body.utf8)))?.error ?? ""
            return Exchange(line: line("\(status)"), frame: .failure(.failed(1, why.isEmpty ? "\(address.host) answered \(status)." : why)))
        case .failed(_, let why):
            return Exchange(line: line(why), frame: .failure(.failed(1, why)))
        }
    }
}
