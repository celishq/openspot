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
        let authorization = Authorization(caller: spot, account: account, servers: servers)
        self.authorization = AuthorizedHost(text: remote.host).map(authorization.covers) == true ? authorization : nil
    }

    func exchange(through fetch: Fetch, in session: URLSession, limit: TimeInterval) async -> Exchange {
        let start = ContinuousClock.now
        let (sent, answer) = await remote.server.answer("\(Server.spotsPath)/\(remote.id)", method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: message.body, through: fetch.waiting(limit), in: session, limit: Fetch.mostLimit, authorize: authorization)
        let took = (ContinuousClock.now - start) / .seconds(1)
        let requestLine = { (outcome: String) in "POST \(sent.absoluteString) · \(outcome) · \(String(format: "%.2f", took)) s" }
        switch answer {
        case .answered(200, _, _, let body):
            return Exchange(requestLine: requestLine("200"), frame: .success(body))
        case .answered(let status, _, _, let body):
            return Exchange(requestLine: requestLine("\(status)"), frame: .failure(.failed(1, remote.server.refusal(status: status, body: body))))
        case .failed(.noAccount, let why), .failed(.refused, let why):
            return Exchange(requestLine: nil, frame: .failure(.failed(1, why)))
        case .failed(_, let why):
            return Exchange(requestLine: requestLine(why), frame: .failure(.failed(1, why)))
        }
    }
}
