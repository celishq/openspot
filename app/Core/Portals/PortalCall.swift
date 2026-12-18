import Foundation

struct PortalCall: Sendable {
    struct Exchange: Sendable {
        let line: String?
        let frame: Result<String, SpotError>
    }

    let spot: Spot
    let portal: Portal
    let message: Message

    init?(spot: Spot, message: Message) {
        guard let portal = spot.portal else { return nil }
        self.spot = spot
        self.portal = portal
        self.message = message
    }

    var refusal: UseRefusal? {
        Fetch.use.flatMap { spot.uses.contains(.network) ? nil : UseRefusal(spot: spot, call: $0) }
    }

    func exchange(through fetch: Fetch, in session: URLSession, limit: TimeInterval) async -> Exchange {
        if let refusal { return Exchange(line: nil, frame: .failure(.failed(1, refusal.lines.trimmingCharacters(in: .newlines)))) }
        let timed = Fetch(configuration: fetch.configuration, wait: limit)
        let start = ContinuousClock.now
        let answer = await timed.answer(portal.url.absoluteString, method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: message.body, in: session, limit: Fetch.mostLimit)
        let took = (ContinuousClock.now - start) / .seconds(1)
        let line = { (outcome: String) in "POST \(portal.url.absoluteString) · \(outcome) · \(String(format: "%.2f", took)) s" }
        switch answer {
        case .answered(200, _, _, let body):
            return Exchange(line: line("200"), frame: .success(body))
        case .answered(let status, _, _, let body):
            return Exchange(line: line("\(status)"), frame: .failure(.failed(1, portal.server.refusal(status: status, body: body))))
        case .failed(_, let why):
            return Exchange(line: line(why), frame: .failure(.failed(1, why)))
        }
    }
}
