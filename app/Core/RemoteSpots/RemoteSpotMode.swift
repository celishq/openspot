import Foundation

@MainActor
final class RemoteSpotMode: OnceMode {
    override class func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: OpenCall?, in runs: SpotRuns) -> Frames {
        let limit = runs.limit(of: message.handler, in: spot, given: limit).seconds
        let isInParts = call != nil && spot.triggers.sendsParts && message.handler == ScriptEntry.show.name
        var message = message
        if isInParts { message.inputs.append(.init(key: Manifest.Triggers.parts, value: "true")) }
        let remote = RemoteSpotCall(spot: spot, message: message, account: runs.api?.account, servers: runs.fetch.choice)
        if let use = Fetch.use { runs.used(use, by: spot) }
        let (stream, halt) = runs.answered { [fetch = runs.fetch, session = runs.remoteSpotSession] soon in
            guard let remote else { return "" }
            let exchange = await remote.exchange(through: fetch, in: session, limit: limit, soon: isInParts ? soon : nil)
            await MainActor.run { call?.requestLine = exchange.requestLine }
            return try exchange.frame.get()
        }
        return (stream, halt, nil)
    }
}
