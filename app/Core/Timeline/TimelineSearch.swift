import Foundation

struct TimelineSearch: Sendable {
    struct Fault: Error {
        let message: String
    }

    let text: String

    func query(from base: Timeline.Query, at now: Date) throws(Fault) -> Timeline.Query {
        var query = base
        var words: [Substring] = []
        let typed = text.split(whereSeparator: \.isWhitespace)
        let isTyping = text.last.map { !$0.isWhitespace } ?? false
        for (index, word) in typed.enumerated() {
            guard let colon = word.firstIndex(of: ":"), colon > word.startIndex else {
                words.append(word)
                continue
            }
            let value = String(word[word.index(after: colon)...])
            let key = word[..<colon].lowercased()
            guard !value.isEmpty else {
                if !Self.keys.contains(key) { words.append(word) }
                continue
            }
            if isTyping, index == typed.count - 1 {
                switch key {
                case "spot": query.aboutStart = value
                case "tag": query.tagStart = value
                case "since", "sort", "is", "on":
                    if let typed = try? Self.query(key, value, from: query, at: now) { query = typed }
                case "-tag": query.untags.insert(value)
                default: words.append(word)
                }
                continue
            }
            if Self.keys.contains(key) {
                query = try Self.query(key, value, from: query, at: now)
            } else {
                words.append(word)
            }
        }
        query.text = words.isEmpty ? nil : words.joined(separator: " ")
        return query
    }

    private static let keys: Set = ["spot", "since", "sort", "is", "on", "tag", "-tag"]

    private static func query(_ key: String, _ value: String, from base: Timeline.Query, at now: Date) throws(Fault) -> Timeline.Query {
        var query = base
        switch key {
        case "spot": query.about = value
        case "since": query.narrow(to: DateInterval(start: try start(value, at: now), end: .distantFuture))
        case "sort": query.order = try order(value)
        case "is": query.isSession = try isSession(value)
        case "on": query.narrow(to: try span(value))
        case "tag": query.tags.insert(value)
        default: query.untags.insert(value)
        }
        return query
    }

    private static func start(_ value: String, at now: Date) throws(Fault) -> Date {
        if value.lowercased() == "today" { return TimelineSpan(size: .day, holding: now).start }
        guard let age = Manifest.Triggers.age(orSeconds: value), age > 0 else {
            throw Fault(message: "since: takes an age, such as 30m, 2h or 7d, or today.")
        }
        return now.addingTimeInterval(-age)
    }

    private static func isSession(_ value: String) throws(Fault) -> Bool {
        let value = value.lowercased()
        if "session".hasPrefix(value) { return true }
        if "entry".hasPrefix(value) { return false }
        throw Fault(message: "is: takes session or entry.")
    }

    private static func span(_ value: String) throws(Fault) -> DateInterval {
        guard let span = TimelineSpan(text: value)?.interval else {
            throw Fault(message: "on: takes a day, an hour or a week, such as 2026-11-26, 2026-11-26T14 or 2026-W48.")
        }
        return span
    }

    private static func order(_ value: String) throws(Fault) -> Timeline.Order {
        guard let order = Timeline.Order.allCases.first(where: { $0.rawValue.hasPrefix(value.lowercased()) }) else {
            throw Fault(message: "sort: takes newest or oldest.")
        }
        return order
    }
}
