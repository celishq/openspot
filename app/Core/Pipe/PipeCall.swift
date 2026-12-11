import Foundation

enum PipeCall: NounCall {
    case input
    case output

    static let noun = CommandNoun("pipe", group: .build, verbs: [
        CommandVerb("in", "", "Prints the stream that the caller pipes into the pipe input of this action, or the bytes of the attachment or the drop it runs on. It runs only in an action that `openspot run`, an attachment or a drop called.", rule: CallRule(flags: .ownProcess)) { $0.none ? Self.input : nil },
        CommandVerb("out", "", "Sends stdin to the caller as the pipe output of this action, or to the clipboard after an attachment or a drop. It runs only in an action that `openspot run`, an attachment or a drop called.", rule: CallRule(flags: .readsInput)) { $0.none ? Self.output : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let word = self == .input ? "in" : "out"
        guard context.runs != nil, let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot pipe \(word)` \(RunCall.runOnly)\n", code: 2) }
        }
        let pipe = caller.request?.pipe
        let handler = caller.request?.handler ?? caller.spot.name
        switch self {
        case .input:
            guard let stream = pipe?.input else { return Self.refusal("\(handler) has no pipe input in this call. Declare one in its spot.toml, such as inputs.picture = \"pipe\", and run it with openspot run.") }
            return { await Self.relay(from: stream, to: context.output) }
        case .output:
            guard let output = pipe?.output else { return Self.refusal("\(handler) has no pipe output in this call. Declare one in its spot.toml, such as outputs.picture = \"pipe\", and run it with openspot run.") }
            return {
                do { try output.refuseBinary("a stream of bytes") } catch { return CommandAnswer(failure: error) }
                return await Self.relay(from: context.stdin, to: output)
            }
        }
    }

    private static func refusal(_ line: String) -> CommandAPI.Work {
        { CommandAnswer(errors: line + "\n", code: 2) }
    }

    private static func relay(from stream: any ByteStream, to output: CommandOutput) async -> CommandAnswer {
        await stream.pump(into: output) ? CommandAnswer() : CommandAnswer(code: CommandOutput.brokenPipeCode)
    }
}
