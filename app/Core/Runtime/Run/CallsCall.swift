import Foundation

enum CallsCall: NounCall {
    case calls

    static let noun = CommandNoun("calls", group: .build, verbs: [
        CommandVerb(
            "", "",
            "Prints serve=<version>, then each later call and each event of the calling spot, for its program to answer on its stdout. It runs only in a run of a spot while its first call is open."
        ) { $0.none ? Self.calls : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let runs = context.runs, let spot = context.linkedSpot, let caller = context.request.caller, let identity = context.request.identity else {
            return { CommandAnswer(errors: "`openspot calls` runs only in a run of a spot, while its first call is open.\n", code: 2) }
        }
        let output = context.output
        return {
            await runs.serve(spot.id, by: identity, call: caller.call) { output.print($0) }
        }
    }
}
