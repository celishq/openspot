import Foundation

@MainActor
final class RemoteSpotMode: OnceMode {
    override class func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: OpenCall?, in runs: SpotRuns) -> Frames {
        let limit = runs.limit(of: message.handler, given: limit)
        let remote = RemoteSpotCall(spot: spot, message: message, account: runs.api?.account)
        if let refusal = remote?.refusal { runs.refused(refusal) } else if let use = Fetch.use { runs.used(use, by: spot) }
        let (stream, halt) = runs.answered { [fetch = runs.fetch, session = runs.remoteSpotSession] in
            guard let remote else { return "" }
            let exchange = await remote.exchange(through: fetch, in: session, limit: limit)
            await MainActor.run { call?.posted = exchange.request }
            return try exchange.frame.get()
        }
        return (stream, halt, nil)
    }
}
