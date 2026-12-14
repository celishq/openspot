import Foundation

extension Manifest {
    public struct Triggers: Equatable, Sendable {
        static let table = "on"
        static let command = ScriptEntry.command.name
        static let search = ScriptEntry.search.name
        static let schedule = ScriptEntry.schedule.name
        static let every = ScriptEntry.every.name
        static let pick = EventName.attachmentPick
        static let keys = [command, search, schedule, every, pick]
        static let events = SpotEvent.all.map(\.name)
        private static let named = [ScriptEntry.show, .press, .drag]
        static let cache = ReservedWord.prefix + ".cache"
        private static let spaces: Set<String> = [ReservedWord.prefix, "clock", "timer"]
        private static let ages: [Character: TimeInterval] = ["s": 1, "m": 60, "h": 3_600, "d": 86_400]

        public let commands: [String]
        public let search: Bool
        public private(set) var lists: Bool
        public let schedule: [CronLine]
        public let every: Int?
        public let pick: AttachmentPick?
        public let events: [String]
        public let aloneEvents: [String]
        public let filters: [String: AnswerPattern]
        public let bindings: [BoundEvent]
        public let fills: [String: TimeInterval]
        public let days: [String: Int]
        public let onlyWhileShown: Set<String>
        var skipped: [String] = []

        public static let panel = Triggers(events: [EventName.panelOpen])
        public static let sheet = Triggers(events: [EventName.sheetOpen])

        public init(
            events: [String] = [], every: Int? = nil, search: Bool = false, lists: Bool = false, pick: AttachmentPick? = nil, commands: [String] = [],
            schedule: [CronLine] = [], filters: [String: AnswerPattern] = [:], bindings: [BoundEvent] = [], fills: [String: TimeInterval] = [:], days: [String: Int] = [:],
            aloneEvents: [String] = [], onlyWhileShown: Set<String> = []
        ) {
            self.commands = commands
            self.search = search
            self.lists = lists
            self.schedule = schedule
            self.every = every
            self.pick = pick
            self.events = events
            self.aloneEvents = aloneEvents
            self.filters = filters
            self.bindings = bindings
            self.fills = fills
            self.days = days
            self.onlyWhileShown = onlyWhileShown
        }

        init(section: String, table: ConfigDocument.Table) throws {
            let fault = { (key: String, reason: String) in SpotError.fault("\(Manifest.fileName): \(section) \(key) \(reason)") }
            var commands: [String] = []
            var search = false
            var schedule: [CronLine] = []
            var every: Int?
            var pick: AttachmentPick?
            var events: [String] = []
            var aloneEvents: [String] = []
            var filters: [String: AnswerPattern] = [:]
            var bindings: [BoundEvent] = []
            var fills: [String: TimeInterval] = [:]
            var days: [String: Int] = [:]
            var onlyWhileShown: Set<String> = []
            var skipped: [String] = []
            for key in table.keys {
                let name = Manifest.path(key).joined(separator: ".")
                let value = table[key]
                switch name {
                case Self.command:
                    guard case .strings(let words)? = value else { throw fault(name, "takes a list of words, such as command = [\"snooze\"].") }
                    if let word = words.first(where: { !Self.isWord($0) }) {
                        throw fault(name, "has a word that cannot follow a /: \(word). Start it with a letter, and use letters, digits, - and _.")
                    }
                    commands = words
                case Self.search:
                    guard case .boolean(let isOn)? = value else { throw fault(name, "takes true, and your spot decides which queries it answers.") }
                    search = isOn
                case Self.schedule:
                    guard case .strings(let lines)? = value else { throw fault(name, "takes a list of cron lines, such as schedule = [\"0 9 * * 1-5\"].") }
                    for line in lines {
                        guard let cron = CronLine(line) else {
                            throw fault(name, "has a line that is not cron: \(line). Write minute, hour, day, month and weekday, such as \"0 9 * * 1-5\".")
                        }
                        schedule.append(cron)
                    }
                case Self.every:
                    guard case .integer(let seconds)? = value, seconds > 0 else { throw fault(name, "takes a whole number of seconds, such as every = 60.") }
                    every = seconds
                case Self.pick:
                    guard case .string(let text)? = value else { throw fault(name, "takes \"browsers\", or a regular expression of the bundle ID of the front app, such as \"openspot.attachment.pick\" = \"^com\\\\.apple\\\\.Safari$\".") }
                    guard let found = AttachmentPick(text) else { throw fault(name, "is not a regular expression: \(text).") }
                    pick = found
                case let event where Self.events.contains(event):
                    guard let known = SpotEvent.named(event) else { continue }
                    let wrong = fault(name, Self.forms(of: known))
                    switch value {
                    case .boolean(let isOn)?:
                        guard isOn else { continue }
                    case .string(let text)? where known.takesValue:
                        guard let pattern = AnswerPattern(text) else { throw fault(name, "is not a regular expression: \(text).") }
                        filters[event] = pattern
                    case .table(let pairs)? where !known.runsAlone:
                        for (key, entry) in pairs {
                            switch (key, entry) {
                            case ("days", .integer(let count)) where known.days != nil && count > 0: days[event] = count
                            case ("value", .string(let text)) where known.takesValue:
                                guard let pattern = AnswerPattern(text) else { throw fault(name, "is not a regular expression: \(text).") }
                                filters[event] = pattern
                            case ("hidden", .boolean(let reaches)): if !reaches { onlyWhileShown.insert(event) }
                            default: throw wrong
                            }
                        }
                    default:
                        throw wrong
                    }
                    if known.runsAlone { aloneEvents.append(event) } else { events.append(event) }
                case let fill where fill.hasPrefix(Self.cache + "."):
                    let cache = String(fill.dropFirst(Self.cache.count + 1))
                    guard SpotCache.isName(cache), case .string(let text)? = value, let age = Self.age(text) else {
                        throw fault(name, "takes the age after which a read runs it, such as \"openspot.cache.rates\" = \"1d\". Use s, m, h or d.")
                    }
                    fills[cache] = age
                case let event where EventName.isName(event) && !Self.spaces.contains(String(event.prefix { $0 != "." })):
                    guard value == .boolean(true) else { throw fault(name, "takes true.") }
                    bindings.append(BoundEvent(key: event))
                default:
                    skipped.append("\(section) \(name)")
                }
            }
            self.init(events: events, every: every, search: search, pick: pick, commands: commands, schedule: schedule, filters: filters, bindings: bindings, fills: fills, days: days, aloneEvents: aloneEvents, onlyWhileShown: onlyWhileShown)
            self.skipped = skipped
        }

        static func age(orSeconds text: String) -> TimeInterval? {
            Int(text).map(TimeInterval.init) ?? age(text)
        }

        private static func forms(of event: SpotEvent) -> String {
            if event.runsAlone { return event.takesValue ? "takes true, or a regular expression of its value." : "takes true." }
            var keys = ["hidden = false"]
            if event.takesValue { keys.insert("value = \"<regex>\"", at: 0) }
            if event.days != nil { keys.insert("days = 30", at: 0) }
            let value = event.takesValue ? ", a regular expression of its value" : ""
            return "takes true\(value), or a table of \(keys.joined(separator: ", ")), such as \"\(event.name)\" = { \(keys[0]) }."
        }

        static func age(_ text: String) -> TimeInterval? {
            guard let unit = text.last.flatMap({ ages[$0] }), let count = Int(text.dropLast()), count > 0 else { return nil }
            return TimeInterval(count) * unit
        }

        var handlers: [ScriptEntry] {
            var handlers = Self.named + events.filter { !ShowEvent.options.contains($0) }.map(ScriptEntry.event)
            if !commands.isEmpty { handlers.append(.command) }
            if search { handlers.append(.search) }
            if !schedule.isEmpty { handlers.append(.schedule) }
            if every != nil { handlers.append(.every) }
            if pick != nil { handlers.append(.event(Self.pick)) }
            handlers += aloneEvents.map(ScriptEntry.event)
            handlers += fills.keys.sorted().map { ScriptEntry.event(Self.cache + "." + $0) }
            return handlers
        }

        private static let opens = [EventName.panelOpen, EventName.sheetOpen, EventName.sheetText]

        public var shows: Bool {
            !events.isEmpty || every != nil || lists
        }

        public var showsOnPanel: Bool {
            events.contains(EventName.panelOpen)
        }

        public func opens(over front: String?) -> Bool {
            guard let filter = filters[EventName.panelOpen] else { return showsOnPanel }
            return front.map(filter.matches) ?? false
        }

        func picks(over front: String?, browsers: [Browser]) -> Bool {
            guard let pick, let front else { return false }
            return pick.matches(front, browsers: browsers)
        }

        public var opensSheet: Bool {
            events.contains(EventName.sheetOpen) || searchesSheet
        }

        public var pages: Bool {
            events.contains(EventName.sheetMore)
        }

        public var searchesSheet: Bool {
            events.contains(EventName.sheetText)
        }

        public var waitsForEvents: Bool {
            !events.isEmpty && every == nil && !lists && !events.contains(where: Self.opens.contains)
        }

        public func admits(_ name: String, value: String?) -> Bool {
            events.contains(name) && !Self.opens.contains(name) && matches(name, value)
        }

        public func reachesHidden(_ name: String) -> Bool {
            !onlyWhileShown.contains(name)
        }

        public func runs(_ name: String, value: String?) -> Bool {
            aloneEvents.contains(name) && matches(name, value)
        }

        private func matches(_ name: String, _ value: String?) -> Bool {
            filters[name]?.matches(value ?? "") ?? true
        }

        public var runsAlone: Bool {
            !schedule.isEmpty || !aloneEvents.isEmpty
        }

        var answersOnly: Bool {
            search && showsNothing
        }

        var showsNothing: Bool {
            events.isEmpty && every == nil
        }

        func listing(_ places: Set<SpotPlace>) -> Triggers {
            var copy = self
            copy.lists = places.contains(.search)
            return copy
        }

        var showing: Triggers {
            Triggers(events: events, every: every, filters: filters, days: days, onlyWhileShown: onlyWhileShown)
        }

        func check(_ manifest: Manifest, name: String) throws {
            if let bound = bindings.first(where: { bound in !manifest.bindings.contains { $0.name == bound.binding } }) {
                throw SpotError.fault("\(name) has [on] \(bound.key), which names no binding \(bound.binding). Add it to [bindings], such as \(bound.binding) = { spot = \"<id>\" }")
            }
            if aloneEvents.contains(EventName.macSleep), !manifest.uses.contains(SpotUse.power.rawValue) {
                throw SpotError.fault("\(name) has [on] \(EventName.macSleep), which holds the sleep of the Mac, so it needs power in uses. Add \"power\" to uses")
            }
            let names = Set(handlers.map(\.name) + events)
            if let action = manifest.actions.first(where: { names.contains($0.id) }) {
                throw SpotError.fault("\(name) has \(action.section), which takes the name of a handler that its [on] calls. Give the action another ID")
            }
            let taken = manifest.actions.map { ($0.section, $0.id, "action") } + manifest.events.map { ("[\(Event.table).\($0.name)]", $0.name, "event") }
                + manifest.bindings.map { ("[\(Binding.table)] \($0.name)", $0.name, "binding") }
            if let (section, word, kind) = taken.first(where: { ReservedWord.isReserved($0.1) }) {
                throw SpotError.fault("\(name) has \(section), and Openspot keeps the word \(word). Give the \(kind) another name.")
            }
        }

        func unheard(by name: String, through spots: [Binding], declared: [String: [String]]) -> String? {
            for bound in bindings {
                guard let spot = spots.first(where: { $0.name == bound.binding })?.spot, let events = declared[spot], !events.contains(bound.event) else { continue }
                return "\(name) has [on] \(bound.key), but \(spot) declares no event \(bound.event). " + (events.isEmpty ? "It declares no [events]." : "Name one of its [events]: \(events.joined(separator: ", "))")
            }
            return nil
        }

        private static func isWord(_ word: String) -> Bool {
            guard word.first?.isLetter == true else { return false }
            return word.allSatisfy { $0.isLetter || $0.isNumber || "-_".contains($0) }
        }
    }
}
