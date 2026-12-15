import Foundation

enum TimelineCall: NounCall {
    case add([String])
    case list(spot: String?, all: Bool, query: Timeline.Query, fold: TimeInterval? = nil)
    case get(String)
    case forget(String)
    case restore(String)
    case tag(String, String, isOn: Bool)
    case keep(String)
    case pause(String)
    case resume

    private static let keys = Thing.Kind.allCases.map(\.rawValue) + notes
    private static let notes = ["title", "detail", "app", "icon", "key", "at", "tag"]
    private static let listForm = "[--spot id] [--all] [--about id] [--within age] [--search words] [--order newest|oldest] [--after id] [--limit n] [--fold age] [--parts hours]"
    private static let each = 8

    static let noun = CommandNoun("timeline", guide: "timeline-and-sessions", verbs: [
        CommandVerb(
            "add", "[input...]",
            rule: CallRule(use: .timeline, used: "added to its timeline")
        ) { Self.add($0.rest) },
        CommandVerb(
            "list", listForm,
            rule: CallRule(use: .timeline, used: "read its timeline")
        ) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            let within = fit.value("--within").map { Manifest.Triggers.age(orSeconds: $0).flatMap { $0 > 0 ? $0 : nil } }
            let order = fit.value("--order").map { Timeline.Order(rawValue: $0) }
            let fold = fit.value("--fold").map { Manifest.Triggers.age(orSeconds: $0).flatMap { $0 > 0 ? $0 : nil } }
            let parts = fit.value("--parts").map(DayParts.init(text:))
            guard within != .some(nil), order != .some(nil), fold != .some(nil), parts != .some(nil), fit.value("--limit").map({ Int($0).map { $0 > 0 } == true }) != false else { return nil }
            let words = [fit.value("--about").map { "spot:\($0) " }, fit.value("--within").map { "since:\($0)" }, fit.value("--search")].compactMap { $0 }
            var query = Timeline.Query(text: words.isEmpty ? nil : words.joined(separator: " "), after: fit.value("--after"), limit: fit.value("--limit").flatMap { Int($0) }, order: order ?? nil)
            if let parts = parts ?? nil { query.parts = parts }
            return Self.list(spot: fit.value(CallWords.spotWord), all: fit.has("--all"), query: query, fold: fold ?? nil)
        },
        CommandVerb("get", "<id>", rule: CallRule(use: .timeline, used: "read an entry")) { $0.one.map(Self.get) },
        CommandVerb("forget", "<id>", rule: CallRule(use: .timeline, used: "forgot an entry")) { $0.one.map(Self.forget) },
        CommandVerb("restore", "<id>", rule: CallRule(use: .timeline, used: "restored an entry")) { $0.one.map(Self.restore) },
        CommandVerb("tag", "<id> <tag>", rule: CallRule(use: .timeline, used: "tagged an entry")) { Self.tagged($0.rest, isOn: true) },
        CommandVerb("untag", "<id> <tag>", rule: CallRule(use: .timeline, used: "untagged an entry")) { Self.tagged($0.rest, isOn: false) },
        CommandVerb("keep", "<days>", rule: CallRule(use: .timeline, used: "changed how long the timeline keeps", onlyPerson: Self.personOnly)) { $0.one.map(Self.keep) },
        CommandVerb("pause", "<age>", rule: CallRule(use: .timeline, used: "paused the timeline", onlyPerson: Self.personOnly)) { $0.one.map(Self.pause) },
        CommandVerb("resume", "", rule: CallRule(use: .timeline, used: "resumed the timeline", onlyPerson: Self.personOnly)) { $0.none ? Self.resume : nil },
    ])

    private static let personOnly = "cannot change the timeline of every spot. Only you can, in the Settings of Timeline or with `openspot timeline` in Terminal."


    static let othersUse = SpotUse.spots

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        var rule = rule
        switch self {
        case .add(let words) where words.isEmpty: rule.flags.insert(.readsInput)
        case .list(let other?, _, _, _) where other != spot: rule.use = Self.othersUse
        case .list(_, true, _, _): rule.use = Self.othersUse
        default: break
        }
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let runs = context.runs else { return CommandAnswer.notRunning("timeline") }
        guard let work = job(in: context, runs: runs) else { return nil }
        return {
            let answer = await work()
            await runs.timelineUsed()
            return answer
        }
    }

    private func job(in context: CallContext, runs: SpotRuns) -> CommandAPI.Work? {
        let caller = context.caller
        let timeline = runs.timeline
        switch self {
        case .add(let words):
            guard let caller else {
                return { CommandAnswer(errors: "`openspot timeline add` runs only from a spot, since an entry belongs to the spot that adds it.\n", code: 1) }
            }
            let spot = caller.id
            if !words.isEmpty {
                var fields: [TextBlock.Field] = []
                for word in words {
                    guard let split = word.firstIndex(of: "="), Self.keys.contains(String(word[..<split])) else {
                        return { CommandAnswer(errors: "`openspot timeline add` does not take \(word). Write text=, url= or file=, and title=, detail=, app=, icon=, key=, at= or tag=.\n", code: 2) }
                    }
                    fields.append(TextBlock.Field(key: String(word[..<split]), value: String(word[word.index(after: split)...])))
                }
                return Self.add(fields, of: spot, to: runs)
            }
            return {
                let blocks = TextBlock.blocks(in: await context.stdin.text())
                let fields = (blocks.first?.fields ?? []).filter { Self.keys.contains($0.key) }
                guard fields.contains(where: { !Self.notes.contains($0.key) }) else { return CommandAnswer() }
                return await Self.add(fields, of: spot, to: runs, peek: Self.peek(in: blocks.dropFirst()))()
            }
        case .list(let other, let all, let query, let fold):
            return Self.read(query, spot: other, all: all, caller: caller, runs: runs) { searched, now in
                if let fold, searched.folds {
                    var recent = searched
                    recent.narrow(to: DateInterval(start: now.addingTimeInterval(-fold), end: .distantFuture))
                    guard let entries = timeline.list(recent, at: now) else { return CommandAnswer() }
                    let isLast = entries.count < (searched.limit ?? .max)
                    let groups = isLast ? timeline.groups(searched, before: now.addingTimeInterval(-fold), each: Self.each, at: now) : []
                    let printed = entries.map(Self.printed) + groups.map { ([$0.block] + $0.entries.map(Self.printed)).joined(separator: "\n") }
                    return CommandAnswer(output: printed.joined(separator: "\n"))
                }
                guard let entries = timeline.list(searched, at: now) else {
                    return CommandAnswer(errors: "The timeline has no entry `\(query.after ?? "")` to list after. Start again with no --after.\n", code: 1)
                }
                return CommandAnswer(output: entries.map(Self.printed).joined(separator: "\n"))
            }
        case .keep(let text):
            guard let days = Int(text), days > 0 else {
                return { CommandAnswer(errors: "`\(text)` is not a count of days. Write a whole number above 0, such as 30.\n", code: 2) }
            }
            return {
                timeline.keep(days: days, at: runs.clock.now())
                return CommandAnswer()
            }
        case .pause(let text):
            guard let age = Manifest.Triggers.age(orSeconds: text), age > 0 else {
                return { CommandAnswer(errors: "`\(text)` is not an age. Write seconds, or a number with s, m, h or d, such as 1h.\n", code: 2) }
            }
            return {
                let now = runs.clock.now()
                timeline.pause(until: now.addingTimeInterval(age), at: now)
                return CommandAnswer()
            }
        case .resume:
            return {
                timeline.pause(until: nil, at: runs.clock.now())
                return CommandAnswer()
            }
        case .get(let id):
            return {
                guard let found = timeline.entry(id), found.forgotten == nil, Self.reaches(found.spot, from: caller) else {
                    return CommandAnswer(errors: "The timeline has no entry `\(id)` that this spot can reach. `openspot timeline list` prints its entries.\n", code: 1)
                }
                switch found.kind {
                case .file: return CommandAnswer(output: found.files.map(\.path).joined(separator: "\n"))
                case .text, .url: return CommandAnswer(output: found.textFile.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) } ?? found.value)
                }
            }
        case .tag(let id, let tag, let isOn):
            return {
                guard !Timeline.hiddenTags.contains(tag) else {
                    return CommandAnswer(errors: "Openspot sets the tag `\(tag)` itself. Use another tag.\n", code: 2)
                }
                guard let found = timeline.entry(id), Self.reaches(found.spot, from: caller), timeline.tag(id, tag, isOn: isOn) != nil else {
                    return CommandAnswer(errors: "The timeline has no entry `\(id)` that this spot can reach. `openspot timeline list` prints its entries.\n", code: 1)
                }
                await runs.timelineChanged(found.spot, by: nil)
                return CommandAnswer()
            }
        case .forget(let id), .restore(let id):
            let isForget = if case .forget = self { true } else { false }
            return {
                let now = runs.clock.now()
                guard let found = timeline.entry(id), Self.reaches(found.spot, from: caller) else {
                    return CommandAnswer(errors: "The timeline has no entry `\(id)` that this spot can reach. `openspot timeline list` prints its entries.\n", code: 1)
                }
                guard (isForget ? timeline.forget(id, at: now) : timeline.restore(id)) != nil else {
                    return CommandAnswer(errors: isForget ? "The entry `\(id)` is already forgotten.\n" : "The entry `\(id)` is not forgotten, or was forgotten more than 10 minutes ago.\n", code: 1)
                }
                await runs.timelineChanged(found.spot, by: nil)
                return CommandAnswer()
            }
        }
    }

    private static func read(_ base: Timeline.Query, spot other: String?, all: Bool, caller: Spot?, runs: SpotRuns, _ answer: @escaping @Sendable (Timeline.Query, Date) -> CommandAnswer) -> CommandAPI.Work {
        let timeline = runs.timeline
        let spots: Set<String>? = all ? nil : other.map { [$0] } ?? caller.map { [$0.id] }
        var query = base
        query.spots = spots
        let reader = caller?.id
        return { [query] in
            if let reader { timeline.note(reader: reader, of: spots) }
            let now = runs.clock.now()
            do throws(TimelineSearch.Fault) {
                return answer(try TimelineSearch(text: query.text ?? "").query(from: query, at: now), now)
            } catch {
                return CommandAnswer(errors: error.message + "\n", code: 2)
            }
        }
    }

    private static func printed(_ entry: TimelineEntry) -> String {
        let peek = entry.peekFile.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }
        return [entry.block, peek].compactMap { $0 }.joined(separator: "\n")
    }

    private static func tagged(_ words: [String], isOn: Bool) -> Self? {
        guard words.count == 2, !words[1].isEmpty else { return nil }
        return .tag(words[0], words[1], isOn: isOn)
    }

    private static func reaches(_ spot: String, from caller: Spot?) -> Bool {
        guard let caller else { return true }
        return caller.id == spot || caller.uses.contains(othersUse)
    }

    private static func peek(in blocks: ArraySlice<TextBlock>) -> [TextBlock] {
        guard let head = blocks.first, BlockKind.peek.holds(head), let id = head.value(BlockKind.peek.word) else { return [] }
        var held: Set<String> = [id]
        var peek = [head]
        for block in blocks.dropFirst() {
            guard let parent = block.value(ViewNode.parentKey), held.contains(parent) else { break }
            if let own = block.fields.first?.value, !own.isEmpty { held.insert(own) }
            peek.append(block)
        }
        return peek
    }

    private static func add(_ fields: [TextBlock.Field], of spot: String, to runs: SpotRuns, peek: [TextBlock] = []) -> CommandAPI.Work {
        let note = { (key: String) in fields.last { $0.key == key }?.value }
        guard let (kind, values) = Thing.Kind.value(in: fields) else {
            return { CommandAnswer(errors: "`openspot timeline add` takes one kind of value: text=, url= or file= once for each file.\n", code: 2) }
        }
        guard values.allSatisfy({ !$0.isEmpty }) else {
            return { CommandAnswer(errors: "`openspot timeline add` takes a value that is not empty.\n", code: 2) }
        }
        var at: Date?
        if let text = note("at") {
            guard let time = SpotTimer.time(of: text) else {
                return { CommandAnswer(errors: "`\(text)` is not a time. Write an ISO 8601 time with its offset, such as 2026-11-20T08:00:00+01:00.\n", code: 2) }
            }
            at = time
        }
        let isOver = peek.map(\.text).joined(separator: "\n").utf8.count > Timeline.peekLimit
        let tags = fields.filter { $0.key == "tag" && !$0.value.isEmpty }.map(\.value)
        let draft = Timeline.Draft(kind: kind, values: values, title: note("title"), app: note("app"), icon: note("icon"), detail: note("detail"), key: note("key"), at: at, peek: isOver ? [] : peek, tags: tags)
        let timeline = runs.timeline
        return {
            do {
                guard let entry = try timeline.add(draft, of: spot, at: runs.clock.now()) else { return CommandAnswer() }
                await runs.timelineChanged(spot, by: spot)
                guard !isOver else { return CommandAnswer(output: entry.id + "\n", errors: "The peek is over 8 KB, so the timeline keeps the entry without it.\n", code: 1) }
                return CommandAnswer(output: entry.id + "\n")
            } catch {
                return CommandAnswer(errors: "Openspot could not keep the entry: \(error.localizedDescription)\n", code: 1)
            }
        }
    }
}
