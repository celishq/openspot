import Foundation

struct RemoteSpotCall: Sendable {
    struct Exchange: Sendable {
        let line: String?
        let frame: Result<String, SpotError>
        let cause: String?
    }

    static let answered = "answered"

    let spot: Spot
    let remote: RemoteSpot
    let message: Message
    let signIn: SignInPolicy?

    init(caller spot: Spot, remote: RemoteSpot, message: Message, signIn: SignInPolicy?) {
        self.spot = spot
        self.remote = remote
        self.message = message
        self.signIn = signIn
    }

    init?(spot: Spot, message: Message, account: Account?) {
        guard let remote = spot.remoteSpot else { return nil }
        let signIn = SignInHost(text: remote.host).flatMap { spot.signInHosts[$0] }.map { _ in SignInPolicy(caller: spot, account: account) }
        self.init(caller: spot, remote: remote, message: message, signIn: signIn)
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
        if let refusal { return Exchange(line: nil, frame: .failure(.failed(1, refusal.lines.trimmingCharacters(in: .newlines))), cause: FetchAnswer.Cause.refused.rawValue) }
        let timed = Fetch(configuration: fetch.configuration, wait: limit)
        let start = ContinuousClock.now
        let answer = await timed.answer(remote.url.absoluteString, method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: message.body, in: session, limit: Fetch.mostLimit, authorize: signIn)
        let took = (ContinuousClock.now - start) / .seconds(1)
        let line = { (outcome: String) in "POST \(remote.url.absoluteString) · \(outcome) · \(String(format: "%.2f", took)) s" }
        switch answer {
        case .answered(200, _, _, let body):
            return Exchange(line: line("200"), frame: .success(body), cause: nil)
        case .answered(let status, _, _, let body):
            return Exchange(line: line("\(status)"), frame: .failure(.failed(1, remote.server.refusal(status: status, body: body))), cause: Self.answered)
        case .failed(let cause, let why) where cause == .noAccount || cause == .refused:
            return Exchange(line: nil, frame: .failure(.failed(1, why)), cause: cause.rawValue)
        case .failed(let cause, let why):
            return Exchange(line: line(why), frame: .failure(.failed(1, why)), cause: cause.rawValue)
        }
    }
}
