import Foundation

enum ServeCall: NounCall {
    case serve

    static let noun = CommandNoun("serve", group: .build, verbs: [
        CommandVerb(
            "", "",
            "Takes each later word of the calling spot in this process. It prints each word as a block: call=<n>, arg=<word>, then its inputs and settings, and a blank line. Answer on your program's stdout with a frame call=<n>, the frames of the answer, then a frame end=<n>. A block stop=<n> asks you to stop that call. It serves until it ends, and the next word then starts your program again. One process of a spot serves at a time. It runs only in a run of a spot, after the run's first word has ended."
        ) { words in words.none ? Self.serve : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let runs = context.runs, let spot = context.channel, let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot serve` \(RunCall.channelOnly)\n", code: 2) }
        }
        let output = context.output
        return {
            await runs.serve(spot.id, by: caller, words: { output.print($0) })
        }
    }
}
