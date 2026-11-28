import Foundation

public struct TimeWords: Sendable {
    public let text: String
    private let languages: [String]
    private let locale: Locale

    public init(_ text: String, languages: [String] = Locale.preferredLanguages, locale: Locale = .current) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.languages = languages
        self.locale = locale
    }

    static func plain(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    public func moment(now: Date? = nil, zone: TimeZone = .current, choices: TimeChoices = TimeChoices()) -> Moment? {
        guard !text.isEmpty else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let clock = now ?? Date()
        let plain = Self.plain(text)
        let english = TimeVocabulary.of(languages).english(of: plain)
        for words in [english, plain] {
            if let found = length(words, clock: clock, calendar: calendar) ?? digits(words, calendar: calendar)
                ?? first(of: words, clock: clock, calendar: calendar) ?? chosen(words, clock: clock, calendar: calendar, choices: choices)
                ?? named(words, clock: clock, calendar: calendar) {
                return found
            }
        }
        for words in [english, text] {
            if let found = TextFinds(words).date(now: now, zone: zone), found.range == words.startIndex..<words.endIndex {
                return Moment(date: found.date, hasTime: found.hasTime)
            }
        }
        return nil
    }

    public func found(now: Date? = nil, zone: TimeZone = .current) -> (moment: Moment, rest: String)? {
        let words = text.split(whereSeparator: \.isWhitespace)
        for start in words.indices.dropFirst() {
            let tail = words[start...].joined(separator: " ")
            if let moment = TimeWords(tail, languages: languages, locale: locale).moment(now: now, zone: zone) {
                return (moment, words[..<start].joined(separator: " "))
            }
        }
        return nil
    }

    private func day(_ date: Date?) -> Moment? {
        date.map { Moment(date: $0, hasTime: false) }
    }

    private func time(_ date: Date?) -> Moment? {
        date.map { Moment(date: $0, hasTime: true) }
    }

    private func length(_ words: String, clock: Date, calendar: Calendar) -> Moment? {
        guard let match = words.wholeMatch(of: /(?:in )?(\d+|an?) ?(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|d|day|days|w|wk|wks|week|weeks|mo|month|months)(?: ?(\d+) ?(?:m|min|mins|minute|minutes)?)?( ago)?/),
              let count = Int(match.1) ?? (match.1.hasPrefix("a") ? 1 : nil) else { return nil }
        let unit = match.2
        let sign = match.4 == nil ? 1 : -1
        let isHours = ["h", "hr", "hrs", "hour", "hours"].contains(unit)
        if match.3 != nil, !isHours || match.4 != nil { return nil }
        if isHours || unit.hasPrefix("m") && !unit.hasPrefix("mo") {
            let minutes = isHours ? count * 60 + (match.3.flatMap { Int($0) } ?? 0) : count
            let start = calendar.dateInterval(of: .minute, for: clock)?.start ?? clock
            return time(calendar.date(byAdding: .minute, value: sign * minutes, to: start))
        }
        let step: Calendar.Component = unit.hasPrefix("d") ? .day : unit.hasPrefix("w") ? .weekOfYear : .month
        return day(calendar.date(byAdding: step, value: sign * count, to: calendar.startOfDay(for: clock)))
    }

    private func digits(_ words: String, calendar: Calendar) -> Moment? {
        guard words.count == 6 || words.count == 8, words.allSatisfy(\.isASCII), words.allSatisfy(\.isNumber),
              let format = DateFormatter.dateFormat(fromTemplate: "ddMMyyyy", options: 0, locale: locale) else { return nil }
        let order = format.filter { "dMy".contains($0) }.reduce(into: "") { order, part in if !order.contains(part) { order.append(part) } }
        guard order.count == 3 else { return nil }
        var parts: [Character: Int] = [:]
        var rest = Substring(words)
        for part in order {
            let size = part == "y" && words.count == 8 ? 4 : 2
            parts[part] = Int(rest.prefix(size))
            rest = rest.dropFirst(size)
        }
        guard let day = parts["d"], let month = parts["M"], var year = parts["y"] else { return nil }
        if words.count == 6 { year += 2000 }
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else { return nil }
        let found = calendar.dateComponents([.year, .month, .day], from: date)
        guard found.year == year, found.month == month, found.day == day else { return nil }
        return self.day(date)
    }

    private func first(of words: String, clock: Date, calendar: Calendar) -> Moment? {
        let today = calendar.startOfDay(for: clock)
        let weekday = calendar.component(.weekday, from: today)
        let monday = calendar.date(byAdding: .day, value: -((weekday + 5) % 7), to: today)
        switch words {
        case "next week": return day(monday.flatMap { calendar.date(byAdding: .day, value: 7, to: $0) })
        case "last week": return day(monday.flatMap { calendar.date(byAdding: .day, value: -7, to: $0) })
        case "next month", "last month":
            let month = calendar.date(byAdding: .month, value: words == "next month" ? 1 : -1, to: today)
            return day(month.flatMap { calendar.dateInterval(of: .month, for: $0)?.start })
        case "next year", "last year":
            let year = calendar.date(byAdding: .year, value: words == "next year" ? 1 : -1, to: today)
            return day(year.flatMap { calendar.dateInterval(of: .year, for: $0)?.start })
        default: return nil
        }
    }

    private func chosen(_ words: String, clock: Date, calendar: Calendar, choices: TimeChoices) -> Moment? {
        let today = calendar.startOfDay(for: clock)
        let minutes = Int(clock.timeIntervalSince(today) / 60)
        let at = { (days: Int, minute: Int) in calendar.date(byAdding: .minute, value: minute, to: calendar.date(byAdding: .day, value: days, to: today) ?? today) }
        switch words {
        case "later":
            if minutes < choices.morning { return time(at(0, choices.morning)) }
            if minutes >= choices.evening { return time(at(1, choices.morning)) }
            return time(calendar.date(byAdding: .hour, value: choices.later, to: calendar.dateInterval(of: .minute, for: clock)?.start ?? clock))
        case "evening", "this evening", "tonight":
            return time(at(minutes >= choices.evening ? 1 : 0, choices.evening))
        case "weekend", "this weekend", "the weekend":
            let weekday = calendar.component(.weekday, from: today)
            let days = (choices.weekend - weekday + 7) % 7
            return day(calendar.date(byAdding: .day, value: days == 0 ? 7 : days, to: today))
        default:
            return nil
        }
    }

    private func named(_ words: String, clock: Date, calendar: Calendar) -> Moment? {
        guard let named = NamedDay(words: words) else { return nil }
        return day(named.next(after: calendar.startOfDay(for: clock), in: calendar))
    }
}
