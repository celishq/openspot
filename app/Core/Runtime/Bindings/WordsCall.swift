import Foundation

enum WordsCall: NounCall {
    case words

    static let noun = CommandNoun("words", group: .build, verbs: [
        CommandVerb(
            "", "",
            "Prints each later word of the calling spot for its program to answer on its stdout. `openspot guide the-protocol/serve-more-words` has its lines."
        ) { words in words.none ? Self.words : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let runs = context.runs, let spot = context.linked, let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot words` \(RunCall.channelOnly)\n", code: 2) }
        }
        let output = context.output
        return {
            await runs.serve(spot.id, by: caller, words: { output.print($0) })
        }
    }
}
