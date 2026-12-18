import Foundation

struct RemoteSpotCall: Sendable {
    struct Exchange: Sendable {
        let request: String?
        let frame: Result<String, SpotError>
    }

    let spot: Spot
    let remote: RemoteSpot
    let message: Message
    let authorization: Authorization?

    init?(spot: Spot, message: Message, account: Account?) {
        guard let remote = spot.remoteSpot else { return nil }
        self.spot = spot
        self.remote = remote
        self.message = message
        authorization = AuthorizedHost(text: remote.host).flatMap { spot.authorizedHosts[$0] }.map { _ in Authorization(caller: spot, account: account) }
    }

    var refusal: UseRefusal? {
        Fetch.use.flatMap { spot.uses.contains(.network) ? nil : UseRefusal(spot: spot, call: $0) }
    }

    func frame(through fetch: Fetch, limit: TimeInterval) async throws -> String {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        return try await exchange(through: fetch, in: session, limit: limit).frame.get()
    }

    func exchange(through fetch: Fetch, in session: URLSession, limit: TimeInterval) async -> Exchange {
        if let refusal { return Exchange(request: nil, frame: .failure(.failed(1, refusal.lines.trimmingCharacters(in: .newlines)))) }
        let timed = Fetch(configuration: fetch.configuration, wait: limit)
        let start = ContinuousClock.now
        let url = OpenspotServers.of().reached(remote.url).absoluteString
        let answer = await timed.answer(url, method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: message.body, in: session, limit: Fetch.mostLimit, authorize: authorization)
        let took = (ContinuousClock.now - start) / .seconds(1)
        let request = { (outcome: String) in "POST \(url) · \(outcome) · \(String(format: "%.2f", took)) s" }
        switch answer {
        case .answered(200, _, _, let body):
            return Exchange(request: request("200"), frame: .success(body))
        case .answered(let status, _, _, let body):
            return Exchange(request: request("\(status)"), frame: .failure(.failed(1, remote.server.refusal(status: status, body: body))))
        case .failed(.noAccount, let why), .failed(.refused, let why):
            return Exchange(request: nil, frame: .failure(.failed(1, why)))
        case .failed(_, let why):
            return Exchange(request: request(why), frame: .failure(.failed(1, why)))
        }
    }
}
