import Foundation

extension Manifest {
    public struct Triggers: Equatable, Sendable {
        static let table = "on"
        static let command = ScriptEntry.command.name
        static let search = ScriptEntry.search.name
        static let schedule = ScriptEntry.schedule.name
        static let every = ScriptEntry.every.name
        static let pick = EventName.attachmentPick
        static let parts = ReservedWord.prefix + ".parts"
        static let skipWhileHidden = "skip-while-hidden"
        static let keys = [command, search, schedule, every, pick, parts, skipWhileHidden]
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
        public let skipWhileHidden: Set<String>
        private(set) var sendsParts = false
        var skipped: [String] = []

        public static let panel = Triggers(events: [EventName.panelOpen])
        public static let sheet = Triggers(events: [EventName.sheetOpen])

        public init(
            events: [String] = [], every: Int? = nil, search: Bool = false, lists: Bool = false, pick: AttachmentPick? = nil, commands: [String] = [],
            schedule: [CronLine] = [], filters: [String: AnswerPattern] = [:], bindings: [BoundEvent] = [], fills: [String: TimeInterval] = [:], days: [String: Int] = [:],
            aloneEvents: [String] = [], skipWhileHidden: Set<String> = []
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
            self.skipWhileHidden = skipWhileHidden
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
            var skipWhileHidden: Set<String> = []
            var sendsParts = false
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
                case Self.parts:
                    guard case .boolean(let isOn)? = value else { throw fault(name, "takes true.") }
                    sendsParts = isOn
                case Self.schedule:
                    guard case .strings(let lines)? = value else { throw fault(name, "takes a list of cron lines, such as schedule = [\"0 9 * * 1-5\"].") }
                    for line in lines {
                        guard let cron = CronLine(line) else {
                            throw fault(name, "has a line that is not cron: \(line). Write minute, hour, day, month and weekday, such as \"0 9 * * 1-5\".")
                        }
                        schedule.append(cron)
                    }
                case Self.skipWhileHidden:
                    guard case .strings(let names)? = value else { throw fault(name, "takes a list of the events of [on] that skip your spot while it is hidden, such as skip-while-hidden = [\"openspot.system.load\"].") }
                    skipWhileHidden = Set(names)
                case Self.every:
                    guard case .integer(let seconds)? = value, seconds > 0 else { throw fault(name, "takes a whole number of seconds, such as every = 60.") }
                    every = seconds
                case Self.pick:
                    guard case .string(let text)? = value else { throw fault(name, "takes \"browsers\", or a regular expression of the bundle ID of the front app, such as \"openspot.attachment.pick\" = \"^com\\\\.apple\\\\.Safari$\".") }
                    guard let found = AttachmentPick(text) else { throw fault(name, "is not a regular expression: \(text).") }
                    pick = found
                case let event where Self.events.contains(event) && SpotEvent.named(event)?.days != nil:
                    let wrong = fault(name, "takes true, or the days ahead it reaches, where day 1 is today, such as \"\(event)\" = { days = 30 }.")
                    switch value {
                    case .boolean(let isOn)?:
                        if isOn { events.append(event) }
                    case .table(let pairs)? where pairs.count == 1:
                        guard case .integer(let count)? = pairs["days"], count > 0 else { throw wrong }
                        events.append(event)
                        days[event] = count
                    default:
                        throw wrong
                    }
                case let event where Self.events.contains(event):
                    let runsAlone = SpotEvent.named(event)?.runsAlone == true
                    switch value {
                    case .boolean(let isOn)?:
                        if isOn, runsAlone { aloneEvents.append(event) } else if isOn { events.append(event) }
                    case .string(let text)?:
                        guard SpotEvent.named(event)?.takesValue == true else { throw fault(name, "has no value to match, so it takes only true.") }
                        guard let pattern = AnswerPattern(text) else { throw fault(name, "is not a regular expression: \(text).") }
                        if runsAlone { aloneEvents.append(event) } else { events.append(event) }
                        filters[event] = pattern
                    default:
                        throw fault(name, "takes true, or a regular expression of its value.")
                    }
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
            if let stray = skipWhileHidden.sorted().first(where: { !events.contains($0) }) {
                throw fault(Self.skipWhileHidden, "names \(stray), which [on] doesn't list as an event that can skip your spot while it is hidden.")
            }
            self.init(events: events, every: every, search: search, pick: pick, commands: commands, schedule: schedule, filters: filters, bindings: bindings, fills: fills, days: days, aloneEvents: aloneEvents, skipWhileHidden: skipWhileHidden)
            self.sendsParts = sendsParts
            self.skipped = skipped
        }

        static func age(orSeconds text: String) -> TimeInterval? {
            Int(text).map(TimeInterval.init) ?? age(text)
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
            !skipWhileHidden.contains(name)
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
            Triggers(events: events, every: every, filters: filters, bindings: bindings, days: days, skipWhileHidden: skipWhileHidden)
        }

        func check(_ manifest: Manifest, name: String) throws {
            if let bound = bindings.first(where: { bound in !manifest.bindings.contains { $0.name == bound.binding } }) {
                throw SpotError.fault("\(name) has [on] \(bound.key), which names no binding \(bound.binding). Add it to [bindings], such as \(bound.binding) = { spot = \"<id>\" }")
            }
            for event in events + aloneEvents {
                guard let use = SpotEvent.named(event)?.needs, !manifest.uses.contains(use) else { continue }
                throw SpotError.fault("\(name) has [on] \(event), which needs \(use.rawValue) in uses. Add \"\(use.rawValue)\" to uses")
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
