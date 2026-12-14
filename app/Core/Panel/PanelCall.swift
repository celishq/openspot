import Foundation

enum PanelCall: NounCall {
    case act(PanelAct, name: String)
    case type(String, pace: Duration, clear: Bool)
    case keys([String])
    case state(json: Bool)
    case wait([(key: String, value: String)], within: TimeInterval)
    case edit(HubTab?)
    case list(PrintForm)
    case top(String, selects: Bool)
    case off(String)

    private static let rule = CallRule(use: .app, used: "drove the panel", inShow: .changes("moves the panel"), flags: .needsApp)
    private static let read = CallRule(flags: .needsApp)
    private static let pace = 80
    private static let within: TimeInterval = 10
    private static let look: Duration = .milliseconds(16)

    static let noun = CommandNoun("panel", group: .app, verbs: [
        CommandVerb("open", "", "Opens the panel, as its key does.", rule: rule) { $0.none ? Self.act(.open, name: "panel open") : nil },
        CommandVerb("close", "", "Closes the panel.", rule: rule) { $0.none ? Self.act(.close, name: "panel close") : nil },
        CommandVerb("reset", "", "Puts the panel back in the middle of the screen, where it opens until you drag it again.", rule: rule) { $0.none ? Self.act(.resetPlace, name: "panel reset") : nil },
        CommandVerb("type", "<text> [--pace <ms>] [--clear]", "Types the text into the field one character at a time, --pace milliseconds apart (80 by default), after the text the field holds, or in place of it with --clear.", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard let pace = fit.value("--pace").map({ Int($0) }) ?? Self.pace, pace >= 0 else { return nil }
            return Self.type(fit.rest[0], pace: .milliseconds(pace), clear: fit.has("--clear"))
        },
        CommandVerb("key", "<key>...", "Presses each key as the keyboard does, such as return, escape, tab, up, down, cmd+k or shift+cmd+[.", rule: rule) { words in
            words.none ? nil : Self.keys(words.rest)
        },
        CommandVerb("press", "<part>", "Presses a part of the open sheet by its id, such as a button.", rule: rule) { words in
            words.one.map { Self.act(.press($0), name: "panel press \($0)") }
        },
        CommandVerb("state", "[--json]", "Prints what the panel shows: open, text, sheet, route, selected, menu, chips and moving.", rule: read) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.state(json: fit.has("--json"))
        },
        CommandVerb("wait", "<key>=<value>... [--within <age>]", "Waits until panel state shows each fact, for 10 s or the age of --within, and fails with the first fact it missed.", rule: read) { words in
            Self.wait(words.rest)
        },
        CommandVerb("edit", "[--tab <tab>]", "Opens the Hub, where you pin your spots to the panel and take them off, at the tab you left it on, or at the tab that --tab names: settings, spots or store.", rule: CallRule(inShow: .changes("opens the panel"))) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            guard let tab = fit.value("--tab").map(HubTab.init(rawValue:)) else { return Self.edit(nil) }
            return tab.map { Self.edit($0) }
        },
        CommandVerb("list", "[--json]", "Prints an item, an item=<id> block, for each of your spots, the ones off the panel first, each with panel=true or panel=false.") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("top", "<id> [--select]", "Puts a spot of yours at the top of the panel, and the other spots move along after it, as a drop in Arrange does. The ones that no longer fit go off the panel. --select also clears the search and selects its card.", rule: CallRule(inShow: .changes("changes the panel"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.top(fit.rest[0], selects: fit.has("--select"))
        },
        CommandVerb("off", "<id>", "Takes a spot of yours off the panel. It stays in the Hub and in search.", rule: CallRule(inShow: .changes("changes the panel"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.off(fit.rest[0])
        },
    ])

    private struct Listed: PrintedRecord {
        let id: String
        let name: String
        let icon: String
        let panel: Bool

        var blocks: [[(String, String?)]] {
            [[("item", id), ("title", name), ("icon", icon), ("detail", panel ? "On the panel" : "Off the panel"), ("panel", String(panel))]]
        }
    }

    static func == (lhs: PanelCall, rhs: PanelCall) -> Bool {
        switch (lhs, rhs) {
        case (.act(let a, let x), .act(let b, let y)): a == b && x == y
        case (.type(let a, let x, let p), .type(let b, let y, let q)): a == b && x == y && p == q
        case (.keys(let a), .keys(let b)): a == b
        case (.state(let a), .state(let b)): a == b
        case (.wait(let a, let x), .wait(let b, let y)): a.map { "\($0.key)=\($0.value)" } == b.map { "\($0.key)=\($0.value)" } && x == y
        case (.edit(let a), .edit(let b)): a == b
        case (.list(let a), .list(let b)): a == b
        case (.top(let a, let x), .top(let b, let y)): a == b && x == y
        default: false
        }
    }

    private static func wait(_ words: [String]) -> PanelCall? {
        var rest = words
        var within = Self.within
        if rest.count >= 2, rest[rest.count - 2] == "--within" {
            guard let age = Manifest.Triggers.age(orSeconds: rest[rest.count - 1]), age > 0 else { return nil }
            within = age
            rest.removeLast(2)
        }
        let facts = rest.compactMap { word -> (key: String, value: String)? in
            guard let mark = word.firstIndex(of: "="), mark != word.startIndex else { return nil }
            return (String(word[..<mark]), String(word[word.index(after: mark)...]))
        }
        guard !facts.isEmpty, facts.count == rest.count else { return nil }
        return .wait(facts, within: within)
    }

    static func key(_ word: String) -> ActionKey? {
        let parts = word.lowercased().split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        guard let name = parts.last, !name.isEmpty else { return nil }
        let modifiers = Set(parts.dropLast())
        guard modifiers.isSubset(of: ["cmd", "shift"]), modifiers.count == parts.count - 1 else { return nil }
        return ActionKey(name: name, isCommand: modifiers.contains("cmd"), isShift: modifiers.contains("shift"))
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .edit(let tab):
            guard let app = context.app else { return CommandAnswer.notRunning("panel edit") }
            return CommandAnswer.work {
                await app.arrange(at: tab)
                return ""
            }
        case .list(let form): return Self.listed(form, in: context)
        case .top(let id, let selects): return Self.placed(id, selects: selects, in: context)
        case .off(let id): return Self.taken(id, in: context)
        default: break
        }
        guard let app = context.app, let clock = context.runs?.clock else { return CommandAnswer.notRunning("panel") }
        return switch self {
        case .edit, .list, .top, .off: nil
        case .act(let act, let name):
            CommandAnswer.work {
                guard await app.take(act) else { throw SpotError.failed(1, Self.refusal(of: act, name: name)) }
                return act == .resetPlace ? "The panel is back in the middle of the screen.\n" : ""
            }
        case .type(let text, let pace, let clear):
            CommandAnswer.work {
                var typed = clear ? "" : await app.panelState().values["text"] ?? ""
                if clear { _ = await app.take(.type("")) }
                for (index, character) in text.enumerated() {
                    if index > 0 { try await clock.sleep(pace, nil) }
                    typed.append(character)
                    _ = await app.take(.type(typed))
                }
                return ""
            }
        case .keys(let words):
            CommandAnswer.work {
                for word in words {
                    guard let key = Self.key(word) else {
                        throw SpotError.failed(1, "Openspot can't press \(word), because it is not a key. Name a key such as return, escape, tab, up, down or cmd+k.")
                    }
                    guard await app.take(.key(key)) else {
                        throw SpotError.failed(1, "Openspot can't press \(word), because nothing in the panel takes it now. Run `openspot panel state` to see what shows.")
                    }
                }
                return ""
            }
        case .state(let json):
            CommandAnswer.work {
                let state = await app.panelState()
                return json ? state.json : state.lines
            }
        case .wait(let facts, let within):
            CommandAnswer.work {
                if let unknown = facts.first(where: { !PanelState.keys.contains($0.key) }) {
                    throw SpotError.failed(1, "The panel has no fact \(unknown.key). Wait for \(PanelState.keys.joined(separator: ", ")).")
                }
                let end = clock.now().addingTimeInterval(within)
                while true {
                    guard let missing = await app.panelState().missing(facts) else { return "" }
                    guard clock.now() < end else {
                        throw SpotError.failed(1, "The panel never showed \(missing) within \(Int(within.rounded())) s. Run `openspot panel state` to see what it shows.")
                    }
                    try await clock.sleep(Self.look, nil)
                }
            }
        }
    }

    private static func listed(_ form: PrintForm, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("panel list") }
        return CommandAnswer.work {
            try form.text(of: await app.panelSpots().map { Listed(id: $0.id, name: $0.name, icon: $0.icon, panel: $0.isOnPanel) })
        }
    }

    private static func placed(_ id: String, selects: Bool, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("panel top") }
        return CommandAnswer.work {
            await app.spotsChanged()
            let name = await app.panelSpots().first { $0.id == id }?.name ?? id
            switch await app.top(id, selects: selects) {
            case .placed(let off) where off.isEmpty: return "\(name) is at the top of the panel.\n"
            case .placed(let off): return "\(name) is at the top of the panel. Moved \(off.joined(separator: ", ")) off the panel.\n"
            case .tooLarge: throw SpotError.failed(1, "\(name) is larger than the panel.")
            case .unknown: throw SpotError.failed(1, "You have no spot `\(id)` to put on top. Run `openspot panel list` to see each one.")
            }
        }
    }

    private static func taken(_ id: String, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning("panel off") }
        return CommandAnswer.work {
            await app.spotsChanged()
            let name = await app.panelSpots().first { $0.id == id }?.name ?? id
            guard await app.takeOff(id) else {
                throw SpotError.failed(1, "You have no spot `\(id)` on the panel. Run `openspot panel list` to see each one.")
            }
            return "\(name) is off the panel.\n"
        }
    }

    private static func refusal(of act: PanelAct, name: String) -> String {
        switch act {
        case .press(let id): "Openspot can't press \(id), because the sheet shows no part \(id). Run `openspot panel state` to see what shows."
        default: "Openspot can't run `openspot \(name)` now."
        }
    }
}
