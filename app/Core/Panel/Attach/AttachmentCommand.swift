import Foundation

enum AttachmentCommand: NounCommand {
    case add([String])
    case clipboard(within: TimeInterval?)

    private static let rule = CallRule(use: .attachment, used: "put a value in the panel's field", flags: .needsApp)

    static let noun = CommandNoun("attachment", group: .build, verbs: [
        CommandVerb(
            "add", "[--id <id>] [--for <time>] [input...]",
            "Puts a value in the panel's field as an attachment of its own, where people press Tab to hand it to a spot that takes its kind: `file=` once for each file, `url=` or `text=`, with `title=`, the app in `app=`, and the picture of its attachment in `icon=`, as `icon` in spot.toml takes it. `--id` names the attachment, and a later add with the same id replaces it. `--for` keeps the attachment that long, such as 90 or 2m, also across opens of the panel; with none, it lasts until the panel closes. With no input it takes the record on stdin that `openspot browser tab` prints, and adds nothing when it holds no value; blocks after the value draw its details, with text, number, series, picture and icon blocks. `clipboard` puts what the clipboard holds: its files, a link, a text or an image, and nothing for a password or a one-time code; with --within, only a copy that Openspot first saw within the age, as `clipboard read` takes it. It works in a show.",
            rule: rule
        ) { words in
            guard words.rest.first == "clipboard" else { return Self.add(words.rest) }
            return ClipboardCommand.within(in: ClipboardCommand.withinForm.fit(Array(words.rest.dropFirst()))).map(Self.clipboard)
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
        guard let callLink = context.request.callLink else {
            return { CommandAnswer(errors: "`openspot attachment add` runs only from a spot, since its value shows as that spot's attachment.\n", code: 1) }
        }
        switch self {
        case .clipboard(let within):
            guard callLink.spot.uses.contains(.clipboard) else {
                return { CommandAnswer(errors: "`openspot attachment add clipboard` needs `clipboard` in the `uses` of your spot.toml. Add it, then open the panel again.\n", code: 1) }
            }
            return Self.addClipboard(context.mac.clipboard, within: within, images: context.places.clipboard, to: runs, from: callLink)
        case .add(let words): return add(words, to: runs, from: callLink, input: context.input)
        }
    }

    private func add(_ words: [String], to runs: SpotRuns, from callLink: CallLink, input: @escaping @Sendable () async -> String) -> CommandAPI.Work {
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
            var fields: [TextBlock.Field] = []
            for word in words {
                guard let split = word.firstIndex(of: "="), Self.keys.contains(String(word[..<split])) else {
                    return { CommandAnswer(errors: "`openspot attachment add` does not take \(word). Write file=, url= or text=, and title=, app= or icon=.\n", code: 2) }
                }
                fields.append(TextBlock.Field(key: String(word[..<split]), value: String(word[word.index(after: split)...])))
            }
            return Self.add(fields, id: id, lasts: lasts ?? nil, to: runs, from: callLink)
        }
        return {
            let blocks = TextBlock.blocks(in: await input())
            let fields = (blocks.first?.fields ?? []).filter { Self.keys.contains($0.key) }
            guard fields.contains(where: { !Self.notes.contains($0.key) }) else { return CommandAnswer() }
            let details = Array(blocks.dropFirst())
            do {
                try ThingHead.check(details)
            } catch {
                return CommandAnswer(errors: "The details after the value of `openspot attachment add` take only text, number, series, picture and icon blocks, not \((error as? SpotError)?.reason ?? "").\n", code: 2)
            }
            return await Self.add(fields, id: id, lasts: lasts ?? nil, details: details, to: runs, from: callLink)()
        }
    }

    private static func addClipboard(_ board: (any MacClipboard)?, within limit: TimeInterval?, images: URL, to runs: SpotRuns, from callLink: CallLink) -> CommandAPI.Work {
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
            if let before = await runs.copy(before: value, of: callLink.spot.id, within: limit) {
                _ = await runs.take(SpotEffect.attachment(before, key: Self.previous), from: callLink)
            }
            _ = await runs.take(SpotEffect.attachment(value), from: callLink)
            return CommandAnswer()
        }
    }

    static let previous = "previous"
    private static let addForm = CommandForm("[--id id] [--for time]")
    private static let notes = ["title", "app", "icon"]
    private static let keys = Thing.Kind.allCases.map(\.rawValue) + notes

    private static func add(_ fields: [TextBlock.Field], id: String?, lasts: TimeInterval?, details: [TextBlock] = [], to runs: SpotRuns, from callLink: CallLink) -> CommandAPI.Work {
        let title = fields.last { $0.key == "title" }?.value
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
            let value = Thing(payload, title: title, app: app, icon: icon, details: details)
            _ = await runs.take(SpotEffect.attachment(value, key: id ?? value.key, lasts: lasts), from: callLink)
            return CommandAnswer()
        }
    }
}
