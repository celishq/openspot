import Foundation

struct RemoteSpotCall: Sendable {
    struct Exchange: Sendable {
        let requestLine: String?
        let frame: Result<String, SpotError>
    }

    let spot: Spot
    let remote: RemoteSpot
    let message: Message
    let authorization: Authorization?

    init?(spot: Spot, message: Message, account: Account?, servers: ServerChoice) {
        guard let remote = spot.remoteSpot else { return nil }
        self.spot = spot
        self.remote = remote
        self.message = message
        authorization = remote.authorization(for: spot, account: account, servers: servers)
    }

    func exchange(through fetch: Fetch, in session: URLSession, limit: TimeInterval, soon: (@Sendable (String) -> Void)? = nil) async -> Exchange {
        let start = ContinuousClock.now
        let reply = await remote.answer(to: message.body, through: fetch.waiting(limit), in: session, limit: Fetch.mostLimit, authorize: authorization, soon: soon)
        let took = (ContinuousClock.now - start) / .seconds(1)
        return Exchange(requestLine: reply.outcome.map { "POST \(reply.sent.absoluteString) · \($0) · \(String(format: "%.2f", took)) s" }, frame: reply.body)
    }
}
