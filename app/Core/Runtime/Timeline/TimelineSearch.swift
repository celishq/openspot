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
            guard let colon = word.firstIndex(of: ":"), colon > word.startIndex, Self.keys.contains(word[..<colon].lowercased()) else {
                words.append(word)
                continue
            }
            let value = String(word[word.index(after: colon)...])
            guard !value.isEmpty else { continue }
            let key = word[..<colon].lowercased()
            if isTyping, index == typed.count - 1 {
                query = (try? Self.query(key, value, isStart: true, from: query, at: now)) ?? query
            } else {
                query = try Self.query(key, value, isStart: false, from: query, at: now)
            }
        }
        query.text = words.isEmpty ? nil : words.joined(separator: " ")
        return query
    }

    private static let keys: Set = ["spot", "since", "sort", "is", "on", "tag", "-tag"]

    private static func query(_ key: String, _ value: String, isStart: Bool, from base: Timeline.Query, at now: Date) throws(Fault) -> Timeline.Query {
        var query = base
        switch key {
        case "spot": query.about = TimelineName(text: value, isStart: isStart)
        case "since": query.narrow(to: DateInterval(start: try start(value, at: now), end: .distantFuture))
        case "sort": query.order = try order(value)
        case "is": query.tags.append(TimelineName(text: try kind(value)))
        case "on": query.narrow(to: try span(value, parts: base.parts))
        case "tag": query.tags.append(TimelineName(text: value, isStart: isStart))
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

    private static func kind(_ value: String) throws(Fault) -> String {
        guard Timeline.sessionTag.hasPrefix(value.lowercased()) else { throw Fault(message: "is: takes session.") }
        return Timeline.sessionTag
    }

    private static func span(_ value: String, parts: DayParts) throws(Fault) -> DateInterval {
        guard let span = TimelineSpan(text: value, parts: parts)?.interval else {
            throw Fault(message: "on: takes a day, a part of a day or a week, such as 2026-11-26, 2026-11-26-morning or 2026-W48.")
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
