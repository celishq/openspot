import Foundation

@MainActor
final class PortalMode: OnceMode {
    override class func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: OpenCall?, in runs: SpotRuns) -> Frames {
        let limit = runs.limit(of: message.handler, given: limit)
        let portal = PortalCall(spot: spot, message: message)
        if let refusal = portal?.refusal { runs.refused(refusal) } else if let use = Fetch.use { runs.used(use, by: spot) }
        let (stream, halt) = runs.answered { [fetch = runs.fetch, session = runs.portalSession] in
            guard let portal else { return "" }
            let exchange = await portal.exchange(through: fetch, in: session, limit: limit)
            await MainActor.run { call?.server = exchange.line }
            return try exchange.frame.get()
        }
        return (stream, halt, nil)
    }
}
