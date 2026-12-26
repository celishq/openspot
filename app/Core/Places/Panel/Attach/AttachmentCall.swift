import Foundation

enum AttachmentCall: NounCall {
    case add([String])
    case clipboard(within: TimeInterval?)

    private static let rule = CallRule(use: .attachment, used: "put a value in the panel's field", flags: .needsApp)

    static let noun = CommandNoun("attachment", verbs: [
        CommandVerb(
            "add", "[--id <id>] [--for <time>] [<key>=<value>...]",
            rule: rule
        ) { Self.add($0.rest) },
        CommandVerb("add clipboard", "[--within <age>]", rule: rule) { words in
            ClipboardCall.within(in: ClipboardCall.withinForm.fit(words.rest)).map(Self.clipboard)
        }
    ])

    static let oneKind = "`openspot attachment add` takes one kind of value: file= once for each file, url= or text=."

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard case .add(let words) = self, words.isEmpty else { return rule }
        var rule = rule
        rule.flags.insert(.readsInput)
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let runs = context.runs else { return CommandAnswer.notRunning("attachment") }
        guard let caller = context.request.caller else {
            return { CommandAnswer(errors: "`openspot attachment add` runs only from a spot, since its value shows as that spot's attachment.\n", code: 1) }
        }
        switch self {
        case .clipboard(let within):
            guard caller.spot.uses.contains(.clipboardRead), !caller.spot.handsClipboard else {
                return { CommandAnswer(errors: "`openspot attachment add clipboard` needs `clipboard-read` in the `uses` of your spot.toml. Add it, then open the panel again.\n", code: 1) }
            }
            return Self.addClipboard(context.mac.clipboard, within: within, images: context.places.clipboard, to: runs, from: caller)
        case .add(let words): return add(words, to: runs, from: caller, stdin: context.stdin)
        }
    }

    private func add(_ words: [String], to runs: SpotRuns, from caller: SpotCaller, stdin: any ByteStream) -> CommandAPI.Work {
        guard let form = Self.addForm.fit(words) else {
            return { CommandAnswer(errors: "`openspot attachment add` takes --id <id> and --for <time> once each, each with its value.\n", code: 2) }
        }
        let id = form.value("--id")
        let lasts = form.value("--for").map { Manifest.Triggers.age(orSeconds: $0).flatMap { $0 > 0 ? $0 : nil } }
        if case .some(nil) = lasts {
            return { CommandAnswer(errors: "`openspot attachment add --for` takes a time, such as 90 or 2m.\n", code: 2) }
        }
        let words = form.rest
        guard words.isEmpty else {
            if let word = words.first(where: { TextBlock.Field(word: $0, keys: Self.keys) == nil }) {
                return { CommandAnswer(errors: "`openspot attachment add` does not take \(word). Write file=, url= or text=, and title=, site=, description=, app= or icon=.\n", code: 2) }
            }
            return Self.add(words.compactMap { TextBlock.Field(word: $0, keys: Self.keys) }, id: id, lasts: lasts ?? nil, to: runs, from: caller)
        }
        return {
            let blocks = TextBlock.blocks(in: await stdin.text())
            let fields = (blocks.first?.fields ?? []).filter { Self.keys.contains($0.key) }
            guard fields.contains(where: { !Self.notes.contains($0.key) }) else { return CommandAnswer() }
            let details = Array(blocks.dropFirst())
            do {
                try ThingHead.check(details)
            } catch {
                return CommandAnswer(errors: "The details after the value of `openspot attachment add` take only text, number, series, picture and icon blocks, not \((error as? SpotError)?.reason ?? "").\n", code: 2)
            }
            return await Self.add(fields, id: id, lasts: lasts ?? nil, details: details, to: runs, from: caller)()
        }
    }

    private static func addClipboard(_ board: (any MacClipboard)?, within limit: TimeInterval?, images: URL, to runs: SpotRuns, from caller: SpotCaller) -> CommandAPI.Work {
        {
            if let limit, await !runs.copyWatch.isSeen(within: limit) { return CommandAnswer() }
            guard let board else { return CommandAnswer() }
            let count = board.count()
            let value: Thing?
            if case .some(let kept) = await runs.copyWatch.value(of: count) {
                value = kept
            } else {
                value = Clipboard(board: board).value(count: count, images: images)
                await runs.copyWatch.keep(value, of: count)
            }
            guard let value else { return CommandAnswer() }
            if let before = await runs.copy(before: value, of: caller.spot.id, within: limit) {
                _ = await runs.take(SpotEffect.attachment(before, key: Self.previous), from: caller)
            }
            _ = await runs.take(SpotEffect.attachment(value), from: caller)
            return CommandAnswer()
        }
    }

    static let previous = "previous"
    private static let addForm = CommandForm("[--id <id>] [--for <time>]")
    private static let notes = ["title", "site", "description", "app", "icon"]
    private static let keys = Thing.Kind.allCases.map(\.rawValue) + notes

    private static func add(_ given: [TextBlock.Field], id: String?, lasts: TimeInterval?, details: [TextBlock] = [], to runs: SpotRuns, from caller: SpotCaller) -> CommandAPI.Work {
        let reach = caller.spot.pictureSites
        let fields = reach.admitted(given)
        let title = fields.last { $0.key == "title" }?.value
        let page = PageHead(site: fields.last { $0.key == "site" }?.value, description: fields.last { $0.key == "description" }?.value)
        let app = fields.last { $0.key == "app" }?.value
        let icon = Icon(text: fields.last { $0.key == "icon" }?.value)
        guard let (kind, values) = Thing.Kind.value(in: fields) else {
            return { CommandAnswer(errors: "\(oneKind)\n", code: 2) }
        }
        return {
            let payload: Thing.Payload = switch kind {
            case .url: .url(values[0])
            case .text: .text(values[0])
            case .file: .files(FileKinds.Disk().read(values))
            }
            let value = Thing(payload, title: title, app: app, icon: icon, page: page, details: reach.admitted(details))
            _ = await runs.take(SpotEffect.attachment(value, key: id ?? value.key, lasts: lasts), from: caller)
            return CommandAnswer()
        }
    }
}
