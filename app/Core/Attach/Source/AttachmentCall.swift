import Foundation

enum AttachmentCall: NounCall {
    case add([String], kept: Int)
    case clipboard(within: TimeInterval?, kept: Int)

    private static let rule = CallRule(use: .attachment, used: "put a value in the panel's field", flags: .needsApp)

    static let noun = CommandNoun("attachment", group: .build, verbs: [
        CommandVerb(
            "add", "[input...] [--kept n]",
            "Puts a value in the panel's field, where people press Tab to hand it to a spot that takes its kind: `file=` once for each file, `url=` or `text=`, with `title=`, the app in `app=`, and the picture of its chip in `icon=`, as `icon` in spot.toml takes it. With no input it takes the record on stdin that `openspot browser tab` prints, and adds nothing when it holds no value; blocks after the value draw its details, with text, number, series, picture and icon blocks. `clipboard` puts what the clipboard holds: its files, a link, a text or an image, and nothing for a password or a one-time code; with --within, only a copy that Openspot first saw within the age, as `clipboard read` takes it. --kept puts after the value the n newest entries of the spot's own timeline, each a chip of its own, and leaves out one that holds a value shown before it; it needs `timeline` in `uses`. It works in a show.",
            rule: rule
        ) { words in
            var rest = words.rest
            var kept = 0
            if let flag = rest.firstIndex(of: "--kept") {
                guard rest.indices.contains(flag + 1), let count = Int(rest[flag + 1]), count > 0 else { return nil }
                kept = count
                rest.removeSubrange(flag...flag + 1)
            }
            guard rest.first == "clipboard" else { return Self.add(rest, kept: kept) }
            return ClipboardCall.within(in: ClipboardCall.withinForm.fit(Array(rest.dropFirst()))).map { Self.clipboard(within: $0, kept: kept) }
        }
    ])

    static let oneKind = "`openspot attachment add` takes one kind of value: file= once for each file, url= or text=."

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard case .add(let words, _) = self, words.isEmpty else { return rule }
        var rule = rule
        rule.flags.insert(.readsInput)
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let runs = context.runs else { return CommandAnswer.notRunning("attachment") }
        guard let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot attachment add` runs only from a spot, since its value shows as that spot's chip.\n", code: 1) }
        }
        let kept: Int
        switch self {
        case .add(_, let count), .clipboard(_, let count): kept = count
        }
        guard kept == 0 || caller.spot.uses.contains(.timeline) else {
            return { CommandAnswer(errors: "`openspot attachment add --kept` needs `timeline` in the `uses` of your spot.toml. Add it, then open the panel again.\n", code: 1) }
        }
        let older = Self.kept(kept, of: caller.spot.id, in: runs)
        switch self {
        case .clipboard(let within, _):
            guard caller.spot.uses.contains(.clipboard) else {
                return { CommandAnswer(errors: "`openspot attachment add clipboard` needs `clipboard` in the `uses` of your spot.toml. Add it, then open the panel again.\n", code: 1) }
            }
            return Self.addClipboard(context.mac.clipboard, within: within, images: context.places.clipboard, older: older, to: runs, from: caller)
        case .add(let words, _): return add(words, older: older, to: runs, from: caller, input: context.input)
        }
    }

    private static func kept(_ count: Int, of spot: String, in runs: SpotRuns) -> @Sendable () -> [Subject] {
        let timeline = runs.timeline
        let clock = runs.clock
        return {
            guard count > 0 else { return [] }
            return (timeline.list(Timeline.Query(spots: [spot], limit: count), at: clock.now()) ?? []).map(\.subject)
        }
    }

    private func add(_ words: [String], older: @escaping @Sendable () -> [Subject], to runs: SpotRuns, from caller: SpotCaller, input: @escaping @Sendable () async -> String) -> CommandAPI.Work {
        guard words.isEmpty else {
            var fields: [TextBlock.Field] = []
            for word in words {
                guard let split = word.firstIndex(of: "="), Self.keys.contains(String(word[..<split])) else {
                    return { CommandAnswer(errors: "`openspot attachment add` does not take \(word). Write file=, url= or text=, and title=, app= or icon=.\n", code: 2) }
                }
                fields.append(TextBlock.Field(key: String(word[..<split]), value: String(word[word.index(after: split)...])))
            }
            return Self.add(fields, older: older, to: runs, from: caller)
        }
        return {
            let blocks = TextBlock.blocks(in: await input())
            let fields = (blocks.first?.fields ?? []).filter { Self.keys.contains($0.key) }
            guard fields.contains(where: { !Self.notes.contains($0.key) }) else { return await Self.take(older(), to: runs, from: caller) }
            let details = Array(blocks.dropFirst())
            do {
                try AttachmentDetails.check(details)
            } catch {
                return CommandAnswer(errors: "The details after the value of `openspot attachment add` take only text, number, series, picture and icon blocks, not \((error as? SpotError)?.reason ?? "").\n", code: 2)
            }
            return await Self.add(fields, details: details, older: older, to: runs, from: caller)()
        }
    }

    private static func addClipboard(_ board: (any MacClipboard)?, within limit: TimeInterval?, images: URL, older: @escaping @Sendable () -> [Subject], to runs: SpotRuns, from caller: SpotCaller) -> CommandAPI.Work {
        {
            if let limit, await !runs.isCopy(within: limit) { return await take(older(), to: runs, from: caller) }
            guard let board else { return await take(older(), to: runs, from: caller) }
            let count = board.count()
            let value: Subject?
            if case .some(let kept) = await runs.keptValue(of: count) {
                value = kept
            } else {
                value = Clipboard(board: board).value(count: count, images: images)
                await runs.keep(value, of: count)
            }
            return await take([value].compactMap { $0 } + older(), to: runs, from: caller)
        }
    }

    private static func take(_ values: [Subject], to runs: SpotRuns, from caller: SpotCaller) async -> CommandAnswer {
        if !values.isEmpty { _ = await runs.take(SpotEffect.attachment(values), from: caller) }
        return CommandAnswer()
    }

    private static let notes = ["title", "app", "icon"]
    private static let keys = Subject.Kind.allCases.map(\.rawValue) + notes

    private static func add(_ fields: [TextBlock.Field], details: [TextBlock] = [], older: @escaping @Sendable () -> [Subject], to runs: SpotRuns, from caller: SpotCaller) -> CommandAPI.Work {
        let title = fields.last { $0.key == "title" }?.value
        let app = fields.last { $0.key == "app" }?.value
        let icon = Icon(text: fields.last { $0.key == "icon" }?.value)
        guard let (kind, values) = Subject.Kind.value(in: fields) else {
            return { CommandAnswer(errors: "\(oneKind)\n", code: 2) }
        }
        return {
            let payload: Subject.Payload = switch kind {
            case .url: .url(values[0])
            case .text: .text(values[0])
            case .file: .files(FileKinds.Disk().read(values))
            }
            return await take([Subject(payload, title: title, app: app, icon: icon, details: details)] + older(), to: runs, from: caller)
        }
    }
}
