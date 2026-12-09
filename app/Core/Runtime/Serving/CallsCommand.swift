import Foundation

enum CallsCommand: NounCommand {
    case calls

    static let noun = CommandNoun("calls", group: .build, verbs: [
        CommandVerb(
            "", "",
            "Prints each later call of the calling spot for its program to answer on its stdout. Serve later calls, in the guide's page of the protocol, has its lines."
        ) { words in words.none ? Self.calls : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let spot = context.linked, let callLink = context.request.callLink, let runs = callLink.runs ?? context.runs else {
            return { CommandAnswer(errors: "`openspot calls` runs only in a run of a spot.\n", code: 2) }
        }
        let (output, peer) = (context.output, context.request.peer)
        return {
            await runs.serve(spot.id, by: callLink, peer: peer, calls: { output.print($0) })
        }
    }
}
