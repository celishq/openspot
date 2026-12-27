import Foundation

@MainActor
final class NewerMacMode: OnceMode {
    override class func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: OpenCall?, in runs: SpotRuns) -> Frames {
        let refusal = spot.neededMacOS.refusal(of: spot.name) ?? ""
        let (stream, halt) = runs.answered { throw SpotError.fault(refusal) }
        return (stream, halt, nil)
    }
}
