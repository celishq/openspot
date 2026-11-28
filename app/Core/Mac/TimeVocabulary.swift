import Foundation
import Synchronization

struct TimeVocabulary: @unchecked Sendable {
    private struct Length {
        let pattern: NSRegularExpression
        let unit: String
    }

    private var words: [String: String] = [:]
    private var lengths: [Length] = []
    private var longest = 1

    private static let kept = Mutex<[String: TimeVocabulary]>([:])
    private static let english = Locale(identifier: "en_US_POSIX")
    private static let counts = [1, 2, 3, 5, 11, 21, 22, 25]

    static func of(_ languages: [String]) -> TimeVocabulary {
        let codes = (["en"] + languages).compactMap { Locale(identifier: $0).language.languageCode?.identifier }.reduce(into: [String]()) { codes, code in
            if !codes.contains(code) { codes.append(code) }
        }
        let key = codes.joined(separator: ",")
        if let found = kept.withLock({ $0[key] }) { return found }
        var merged = TimeVocabulary()
        for code in codes { merged.take(TimeVocabulary(language: code)) }
        kept.withLock { $0[key] = merged }
        return merged
    }

    func english(of plain: String) -> String {
        for length in lengths {
            let range = NSRange(plain.startIndex..., in: plain)
            guard let found = length.pattern.firstMatch(in: plain, range: range), let count = Range(found.range(at: 1), in: plain) else { continue }
            return "in \(plain[count]) \(length.unit)"
        }
        let tokens = plain.split(separator: " ").map(String.init)
        var out: [String] = []
        var index = 0
        while index < tokens.count {
            var size = min(longest, tokens.count - index)
            while size > 0 {
                let phrase = tokens[index..<index + size].joined(separator: " ")
                if let word = words[phrase] {
                    out.append(word)
                    break
                }
                size -= 1
            }
            if size == 0 {
                out.append(tokens[index])
                index += 1
            } else {
                index += size
            }
        }
        return out.joined(separator: " ")
    }

    private init() {}

    private init(language code: String) {
        let locale = Locale(identifier: code)
        let named = RelativeDateTimeFormatter()
        named.locale = locale
        named.dateTimeStyle = .named
        for (parts, word) in [
            (DateComponents(day: -1), "yesterday"), (DateComponents(day: 0), "today"), (DateComponents(day: 1), "tomorrow"),
            (DateComponents(weekOfMonth: 1), "next week"), (DateComponents(month: 1), "next month"), (DateComponents(year: 1), "next year"),
        ] {
            add(named.localizedString(from: parts), as: word)
        }
        let local = DateFormatter()
        local.locale = locale
        let english = DateFormatter()
        english.locale = Self.english
        for (names, englishNames) in [
            (local.weekdaySymbols, english.weekdaySymbols), (local.standaloneWeekdaySymbols, english.weekdaySymbols),
            (local.shortWeekdaySymbols, english.shortWeekdaySymbols), (local.shortStandaloneWeekdaySymbols, english.shortWeekdaySymbols),
            (local.monthSymbols, english.monthSymbols), (local.standaloneMonthSymbols, english.monthSymbols),
            (local.shortMonthSymbols, english.shortMonthSymbols), (local.shortStandaloneMonthSymbols, english.shortMonthSymbols),
        ] {
            for (name, englishName) in zip(names ?? [], englishNames ?? []) { add(name, as: englishName.lowercased()) }
        }
        let numeric = RelativeDateTimeFormatter()
        numeric.locale = locale
        numeric.dateTimeStyle = .numeric
        for style in [RelativeDateTimeFormatter.UnitsStyle.full, .short, .abbreviated] {
            numeric.unitsStyle = style
            for (unit, parts) in [("minutes", \DateComponents.minute), ("hours", \.hour), ("days", \.day), ("weeks", \.weekOfMonth), ("months", \.month)] {
                for count in Self.counts {
                    var components = DateComponents()
                    components[keyPath: parts] = count
                    addLength(numeric.localizedString(from: components), count: count, unit: unit)
                }
            }
        }
    }

    private mutating func add(_ name: String, as word: String) {
        var phrase = TimeWords.plain(name)
        while phrase.hasSuffix(".") { phrase.removeLast() }
        guard !phrase.isEmpty, words[phrase] == nil else { return }
        words[phrase] = word
        longest = max(longest, phrase.split(separator: " ").count)
    }

    private mutating func addLength(_ text: String, count: Int, unit: String) {
        let plain = TimeWords.plain(text)
        let runs = plain.ranges(of: /\d+/)
        guard runs.count == 1, let run = runs.first, plain[run] == String(count) else { return }
        let pattern = "^" + NSRegularExpression.escapedPattern(for: String(plain[..<run.lowerBound])) + "(\\d+)" + NSRegularExpression.escapedPattern(for: String(plain[run.upperBound...])) + "$"
        guard !lengths.contains(where: { $0.pattern.pattern == pattern }), let expression = try? NSRegularExpression(pattern: pattern) else { return }
        lengths.append(Length(pattern: expression, unit: unit))
    }

    private mutating func take(_ other: TimeVocabulary) {
        for (phrase, word) in other.words where words[phrase] == nil { words[phrase] = word }
        for length in other.lengths where !lengths.contains(where: { $0.pattern.pattern == length.pattern.pattern }) { lengths.append(length) }
        longest = max(longest, other.longest)
    }
}
