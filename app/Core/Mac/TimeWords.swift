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

    public func moment(now: Date? = nil, zone: TimeZone = .current) -> FoundDate? {
        guard !text.isEmpty else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let clock = now ?? Date()
        let plain = Self.plain(text)
        let english = TimeVocabulary.of(languages).english(of: plain)
        for words in [english, plain] {
            if let found = length(words, clock: clock, calendar: calendar) ?? digits(words, clock: clock, calendar: calendar)
                ?? first(of: words, clock: clock, calendar: calendar) ?? named(words, clock: clock, calendar: calendar) {
                return found
            }
        }
        for words in [english, text] {
            if let found = TextFinds(words).date(now: now, zone: zone), found.range == words.startIndex..<words.endIndex {
                return FoundDate(date: found.date, hasTime: found.hasTime, range: whole, length: found.length)
            }
        }
        return nil
    }

    private var whole: Range<String.Index> {
        text.startIndex..<text.endIndex
    }

    private func day(_ date: Date?) -> FoundDate? {
        date.map { FoundDate(date: $0, hasTime: false, range: whole, length: nil) }
    }

    private func length(_ words: String, clock: Date, calendar: Calendar) -> FoundDate? {
        guard let match = words.wholeMatch(of: /(?:in )?(\d+) ?(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|d|day|days|w|wk|wks|week|weeks|mo|month|months)(?: ?(\d+) ?(?:m|min|mins|minute|minutes)?)?/),
              let count = Int(match.1) else { return nil }
        let unit = match.2
        let isHours = ["h", "hr", "hrs", "hour", "hours"].contains(unit)
        if match.3 != nil, !isHours { return nil }
        if isHours || unit.hasPrefix("m") && !unit.hasPrefix("mo") {
            let minutes = isHours ? count * 60 + (match.3.flatMap { Int($0) } ?? 0) : count
            let start = calendar.dateInterval(of: .minute, for: clock)?.start ?? clock
            return calendar.date(byAdding: .minute, value: minutes, to: start).map { FoundDate(date: $0, hasTime: true, range: whole, length: nil) }
        }
        let step: Calendar.Component = unit.hasPrefix("d") ? .day : unit.hasPrefix("w") ? .weekOfYear : .month
        return day(calendar.date(byAdding: step, value: count, to: calendar.startOfDay(for: clock)))
    }

    private func digits(_ words: String, clock: Date, calendar: Calendar) -> FoundDate? {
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

    private func first(of words: String, clock: Date, calendar: Calendar) -> FoundDate? {
        let today = calendar.startOfDay(for: clock)
        switch words {
        case "next week":
            let weekday = calendar.component(.weekday, from: today)
            let days = (9 - weekday) % 7
            return day(calendar.date(byAdding: .day, value: days == 0 ? 7 : days, to: today))
        case "next month":
            let month = calendar.date(byAdding: .month, value: 1, to: today)
            return day(month.flatMap { calendar.dateInterval(of: .month, for: $0)?.start })
        case "next year":
            let year = calendar.date(byAdding: .year, value: 1, to: today)
            return day(year.flatMap { calendar.dateInterval(of: .year, for: $0)?.start })
        default:
            return nil
        }
    }

    private func named(_ words: String, clock: Date, calendar: Calendar) -> FoundDate? {
        guard let named = NamedDay(words: words) else { return nil }
        return day(named.next(after: calendar.startOfDay(for: clock), in: calendar))
    }
}
