import Foundation

enum RunCall: NounCall {
    case run(binding: String, action: String, inputs: [TextBlock.Field], out: String?, stdin: String?)

    static let runOnly = "runs only in a run of a spot."
    private static let outWord = "--out"
    private static let stdinWord = "--stdin"

    static let noun = CommandNoun("run", group: .build, verbs: [
        CommandVerb(
            "", "<binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]",
            "Runs an action of a spot that the [bindings] of the calling spot names, with its inputs checked, and waits for its values. It prints the out.<name> lines, or one value with --out. --stdin reads that input from stdin. Stdin is the stream of a pipe input, and a pipe output streams to stdout in place of the out.<name> lines. An action that answers with a view shows it over the sheet until a press in it gives values; a close of it exits 4. It runs only in a run of a spot.",
            rule: CallRule(flags: .readsInput)
        ) { words in parse(words.rest) }
    ])

    private static func parse(_ words: [String]) -> (any NounCall)? {
        var target: String?
        var pairs: [String] = []
        var out: String?
        var stdin: String?
        var index = 0
        while index < words.count {
            let word = words[index]
            index += 1
            if word == outWord || word == stdinWord {
                guard index < words.count else { return nil }
                if word == outWord { out = words[index] } else { stdin = words[index] }
                index += 1
            } else if target == nil {
                target = word
            } else {
                pairs.append(word)
            }
        }
        guard let target else { return nil }
        let inputs: [TextBlock.Field]
        do {
            inputs = try Manifest.InputCheck.fields(of: pairs, as: .input)
        } catch {
            return CallFault.refused(SpotRuns.reason(error))
        }
        guard let named = Self.target(target) else {
            return CallFault.refused("`\(target)` names no action of a binding. Write <binding>.<action>, such as picker.pick.")
        }
        return Self.run(binding: named.binding, action: named.action, inputs: inputs, out: out, stdin: stdin)
    }

    static func target(_ text: String) -> (binding: String, action: String)? {
        guard let dot = text.firstIndex(of: "."), dot != text.startIndex, text.index(after: dot) != text.endIndex else { return nil }
        return (String(text[..<dot]), String(text[text.index(after: dot)...]))
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .run(let name, let action, let inputs, let out, let stdin) = self else { return nil }
        guard let runs = context.runs, let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot run` \(Self.runOnly)\n", code: 2) }
        }
        let spot = caller.spot
        guard let binding = spot.bindings.first(where: { $0.name == name }) else {
            return { CommandAnswer(errors: "\(spot.name) has no binding \(name). Add it to the [bindings] of its spot.toml, such as \(name) = { spot = \"<id>\" }.\n", code: 2) }
        }
        let run = BoundRun(binding: binding, action: action, inputs: inputs, out: out, stdin: stdin.map { name in (name, context.input) }, isPiped: context.request.isPiped, inputChunk: context.inputChunk, output: context.output)
        return { [app = context.app] in
            let end = await runs.run(run, from: caller, app: app)
            switch end {
            case .values(let values), .piped(let values):
                let output = out.map { name in values.filter { $0.key == name }.map { $0.value + "\n" }.joined() }
                if case .piped = end { return CommandAnswer(output: output ?? "") }
                return CommandAnswer(output: output ?? TextBlock(fields: [.init(key: RootKey.out, value: "")] + values.map { .init(key: $0.key, value: $0.value) }).text)
            case .failed(let line), .refused(let line), .unanswered(let line):
                return CommandAnswer(errors: line + "\n", code: end.code)
            case .cancelled:
                return CommandAnswer(code: end.code)
            }
        }
    }
}
