import Foundation

enum TimelineCall: NounCall {
    case add([String])
    case list(spot: String?, all: Bool, query: Timeline.Query)
    case get(String)
    case forget(String)
    case restore(String)
    case tag(String, String, isOn: Bool)
    case pause(String)
    case resume
    case delete(since: String, spot: String?)
    case lock
    case unlock
    case open(spot: String?)
    case picture(String, to: String?, isAdd: Bool)

    private static let keys = Thing.Kind.allCases.map(\.rawValue) + notes
    private static let notes = ["title", "detail", "app", "icon", "key", "at", "tag", "keep", "picture"]
    private static let listForm = "[--spot <id>] [--all] [--about <id>] [--within <age>] [--search <words>] [--order newest|oldest] [--after <id>] [--limit <n>]"

    static let noun = CommandNoun("timeline", verbs: [
        CommandVerb(
            "add", "[<key>=<value>...]",
            rule: CallRule(use: .timeline, used: "added to its timeline")
        ) { Self.add($0.rest) },
        CommandVerb(
            "list", listForm,
            rule: CallRule(use: .timeline, used: "read its timeline")
        ) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            let within = fit.value("--within").map { Manifest.Triggers.age(orSeconds: $0).flatMap { $0 > 0 ? $0 : nil } }
            let order = fit.value("--order").map { Timeline.Order(rawValue: $0) }
            guard within != .some(nil), order != .some(nil), fit.value("--limit").map({ Int($0).map { $0 > 0 } == true }) != false else { return nil }
            let words = [fit.value("--about").map { "spot:\($0) " }, fit.value("--within").map { "since:\($0)" }, fit.value("--search")].compactMap { $0 }
            let query = Timeline.Query(text: words.isEmpty ? nil : words.joined(separator: " "), after: fit.value("--after"), limit: fit.value("--limit").flatMap { Int($0) }, order: order ?? nil)
            return Self.list(spot: fit.value(CallWords.spotWord), all: fit.has("--all"), query: query)
        },
        CommandVerb("get", "<id>", rule: CallRule(use: .timeline, used: "read an entry")) { $0.one.map(Self.get) },
        CommandVerb("forget", "<id>", rule: CallRule(use: .timeline, used: "forgot an entry")) { $0.one.map(Self.forget) },
        CommandVerb("restore", "<id>", rule: CallRule(use: .timeline, used: "restored an entry")) { $0.one.map(Self.restore) },
        CommandVerb("tag", "<id> <tag>", rule: CallRule(use: .timeline, used: "tagged an entry")) { Self.tagged($0.rest, isOn: true) },
        CommandVerb("untag", "<id> <tag>", rule: CallRule(use: .timeline, used: "untagged an entry")) { Self.tagged($0.rest, isOn: false) },
        CommandVerb("pause", "<age>", rule: CallRule(use: .timeline, used: "paused the timeline", onlyPerson: Self.personOnly)) { $0.one.map(Self.pause) },
        CommandVerb("resume", "", rule: CallRule(use: .timeline, used: "resumed the timeline", onlyPerson: Self.personOnly)) { $0.none ? Self.resume : nil },
        CommandVerb("picture", "<id> [file | -] [--add]", rule: CallRule(use: .timeline, used: "read the picture of an entry")) { words in
            guard let fit = words.fit, (1...2).contains(fit.rest.count), !fit.has("--add") || fit.rest.count == 1 else { return nil }
            return Self.picture(fit.rest[0], to: fit.rest.dropFirst().first, isAdd: fit.has("--add"))
        },
        CommandVerb("open", "[--spot <id>]", rule: CallRule(use: .timeline, used: "opened the Timeline", inShow: .changes("opens the Timeline"))) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.open(spot: fit.value(CallWords.spotWord))
        },
        CommandVerb("lock", "", rule: CallRule(use: .timeline, used: "locked the timeline")) { $0.none ? Self.lock : nil },
        CommandVerb("unlock", "", rule: CallRule(use: .timeline, used: "unlocked the timeline")) { $0.none ? Self.unlock : nil },
        CommandVerb("delete", "<age> [--spot <id>]", rule: CallRule(use: .timeline, used: "deleted from the timeline", onlyPerson: Self.personOnly)) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.delete(since: fit.rest[0], spot: fit.value(CallWords.spotWord))
        },
    ])

    private static let personOnly = "cannot change the timeline of every spot. Only you can, in the Settings of Timeline or with `openspot timeline` in Terminal."


    static let othersUse = SpotUse.spots
    static let unlockReason = "unlock your Timeline"
    static let lockedFault = CommandAnswer(errors: "Your Timeline is locked. Run `openspot timeline unlock` to unlock it with Touch ID.\n", code: 3)

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        var rule = rule
        switch self {
        case .add(let words) where words.isEmpty: rule.flags.insert(.readsInput)
        case .picture(_, _, true): rule.flags.insert(.readsInput)
        case .list(let other?, _, _) where other != spot: rule.use = Self.othersUse
        case .list(_, true, _): rule.use = Self.othersUse
        default: break
        }
        return rule
    }

    var reached: ReachedSpots {
        switch self {
        case .list(_, true, _), .list(nil, _, _), .open(nil), .delete(_, nil), .pause, .resume, .lock, .unlock: .every
        case .list(let spot?, _, _), .open(let spot?), .delete(_, let spot?): .one(spot)
        case .add, .get, .forget, .restore, .tag, .picture: .none
        }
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
                if let word = words.first(where: { TextBlock.Field(word: $0, keys: Self.keys) == nil }) {
                    return { CommandAnswer(errors: "`openspot timeline add` does not take \(word). Write text=, url= or file=, and title=, detail=, app=, icon=, key=, at=, tag= or keep=.\n", code: 2) }
                }
                return Self.add(caller.pictureSites.admitted(words.compactMap { TextBlock.Field(word: $0, keys: Self.keys) }), of: spot, to: runs, in: context)
            }
            return {
                let blocks = caller.pictureSites.admitted(TextBlock.blocks(in: await context.stdin.text()))
                let fields = (blocks.first?.fields ?? []).filter { Self.keys.contains($0.key) }
                guard fields.contains(where: { !Self.notes.contains($0.key) }) else { return CommandAnswer() }
                return await Self.add(fields, of: spot, to: runs, in: context, peek: Self.peek(in: blocks.dropFirst()))()
            }
        case .list(let other, let all, let query):
            return Self.read(query, spot: other, all: all, caller: caller, runs: runs) { searched, now in
                guard let entries = timeline.list(searched, at: now) else {
                    return CommandAnswer(errors: "The timeline has no entry `\(query.after ?? "")` to list after. Start again with no --after.\n", code: 1)
                }
                return CommandAnswer(output: entries.map { Self.printed($0, in: timeline) }.joined(separator: "\n"))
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
        case .picture(let id, let file, true):
            guard let caller else { return { CommandAnswer(errors: "`openspot timeline picture --add` runs only from the spot that added the entry.\n", code: 1) } }
            return {
                let data = await context.stdin.bytes()
                guard !data.isEmpty, timeline.keep(picture: data, of: id, by: caller.id) != nil else {
                    return CommandAnswer(errors: "\(caller.name) has no entry `\(id)` to keep a picture of, or the picture is over 25 MB.\n", code: 1)
                }
                await runs.timelineChanged(caller.id, by: caller.id)
                return CommandAnswer()
            }
        case .picture(let id, let file, false):
            let place = file.map { SpotPath(typed: $0, in: context) }
            return { [output = context.output] in
                guard !timeline.isLocked(at: runs.clock.now()) else { return Self.lockedFault }
                guard let found = timeline.entry(id), found.forgotten == nil, Self.reaches(found.spot, from: caller), let data = timeline.picture(of: found) else {
                    return CommandAnswer(errors: "The timeline has no picture of `\(id)` that this spot can reach.\n", code: 1)
                }
                guard let place, place.given != "-" else {
                    output.write(data)
                    return CommandAnswer()
                }
                do {
                    try data.write(to: try place.writable(), options: .atomic)
                } catch let refusal as SpotError {
                    return CommandAnswer(failure: refusal)
                } catch {
                    return CommandAnswer(errors: "Openspot cannot write the picture to \(place.given).\n", code: 1)
                }
                return CommandAnswer()
            }
        case .open(let spot):
            guard let app = context.app else { return CommandAnswer.notRunning("timeline open") }
            return {
                await app.openTimeline(spot: spot)
                return CommandAnswer()
            }
        case .lock:
            return {
                timeline.lock()
                return CommandAnswer()
            }
        case .unlock:
            guard let app = context.app else { return CommandAnswer.notRunning("timeline unlock") }
            return {
                guard await app.allows(Self.unlockReason) else { return CommandAnswer(errors: "Touch ID didn't pass, so your Timeline stays locked.\n", code: 1) }
                timeline.unlock(at: runs.clock.now())
                await runs.timelineUnlocked()
                return CommandAnswer()
            }
        case .delete(let text, let spot):
            guard let age = Manifest.Triggers.age(orSeconds: text), age > 0 else {
                return { CommandAnswer(errors: "`\(text)` is not an age. Write seconds, or a number with s, m, h or d, such as 15m.\n", code: 2) }
            }
            return {
                let now = runs.clock.now()
                let gone = timeline.delete(since: now.addingTimeInterval(-age), of: spot)
                for spot in Set(gone) { await runs.timelineChanged(spot, by: nil) }
                return CommandAnswer(output: "\(gone.count)\n")
            }
        case .get(let id):
            return {
                guard !timeline.isLocked(at: runs.clock.now()) else { return Self.lockedFault }
                guard let found = timeline.entry(id), found.forgotten == nil, Self.reaches(found.spot, from: caller) else {
                    return CommandAnswer(errors: "The timeline has no entry `\(id)` that this spot can reach. `openspot timeline list` prints its entries.\n", code: 1)
                }
                return CommandAnswer(output: found.read().text)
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
            guard !timeline.isLocked(at: now) else { return Self.lockedFault }
            timeline.used(at: now)
            do throws(TimelineSearch.Fault) {
                return answer(try TimelineSearch(text: query.text ?? "").query(from: query, at: now), now)
            } catch {
                return CommandAnswer(errors: error.message + "\n", code: 2)
            }
        }
    }

    private static func printed(_ entry: TimelineEntry, in timeline: Timeline) -> String {
        let peek = timeline.peek(of: entry)
        return [entry.block, peek].compactMap { $0 }.joined(separator: "\n")
    }

    private static func tagged(_ words: [String], isOn: Bool) -> Self? {
        guard words.count == 2, !words[1].isEmpty else { return nil }
        return .tag(words[0], words[1], isOn: isOn)
    }

    private static func reaches(_ spot: String, from caller: Spot?) -> Bool {
        guard let caller else { return true }
        return caller.id == spot || caller.uses.contains(othersUse) && caller.listed[othersUse].map { $0.keys.contains(spot) } != false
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

    private static func add(_ fields: [TextBlock.Field], of spot: String, to runs: SpotRuns, in context: CallContext, peek: [TextBlock] = []) -> CommandAPI.Work {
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
        var keep: TimeInterval?
        if let text = note("keep") {
            guard let span = Manifest.Triggers.age(text) else {
                return { CommandAnswer(errors: "`keep=\(text)` is not a span. Write a count and a unit, such as keep=1h or keep=7d.\n", code: 2) }
            }
            keep = span
        }
        var picture: Data?
        if let path = note("picture") {
            let url: URL
            do { url = try SpotPath(typed: path, in: context).readable() } catch { return { CommandAnswer(failure: error) } }
            guard (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map({ Int64($0) <= Timeline.entryLimit }) == true, let data = try? Data(contentsOf: url) else {
                return { CommandAnswer(errors: "`picture=\(path)` is not a file of up to 25 MB.\n", code: 2) }
            }
            picture = data
        }
        let isOver = peek.map(\.text).joined(separator: "\n").utf8.count > Timeline.peekLimit
        let tags = fields.filter { $0.key == "tag" && !$0.value.isEmpty }.map(\.value)
        var draft = Timeline.Draft(kind: kind, values: values, title: note("title"), app: note("app"), icon: note("icon"), detail: note("detail"), key: note("key"), at: at, peek: isOver ? [] : peek, tags: tags, keep: keep)
        draft.picture = picture
        let timeline = runs.timeline
        return { [draft] in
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
