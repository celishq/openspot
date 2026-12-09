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
        guard let runs = context.runs, let spot = context.linked, let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot calls` \(RunCommand.channelOnly)\n", code: 2) }
        }
        let output = context.output
        return {
            await runs.serve(spot.id, by: caller, calls: { output.print($0) })
        }
    }
}
