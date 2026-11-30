import Foundation

struct TimelineSearch: Sendable {
    struct Fault: Error {
        let message: String
    }

    let text: String

    func query(from base: Timeline.Query, at now: Date) throws(Fault) -> Timeline.Query {
        var query = base
        var words: [Substring] = []
        for word in text.split(whereSeparator: \.isWhitespace) {
            guard let colon = word.firstIndex(of: ":"), colon > word.startIndex else {
                words.append(word)
                continue
            }
            let value = String(word[word.index(after: colon)...])
            switch word[..<colon].lowercased() {
            case "spot": if !value.isEmpty { query.about = value }
            case "since": if !value.isEmpty { query.narrow(to: DateInterval(start: try Self.start(value, at: now), end: .distantFuture)) }
            case "sort": if !value.isEmpty { query.order = try Self.order(value) }
            case "is": if !value.isEmpty { query.isSession = try Self.isSession(value) }
            case "on": if !value.isEmpty { query.narrow(to: try Self.span(value)) }
            case "tag": if !value.isEmpty { query.tags.insert(value) }
            case "-tag": if !value.isEmpty { query.untags.insert(value) }
            default: words.append(word)
            }
        }
        query.text = words.isEmpty ? nil : words.joined(separator: " ")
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
        switch value.lowercased() {
        case "session": return true
        case "entry": return false
        default: throw Fault(message: "is: takes session or entry.")
        }
    }

    private static func span(_ value: String) throws(Fault) -> DateInterval {
        guard let span = TimelineSpan(text: value)?.interval else {
            throw Fault(message: "on: takes a day, an hour or a week, such as 2026-11-26, 2026-11-26T14 or 2026-W48.")
        }
        return span
    }

    private static func order(_ value: String) throws(Fault) -> Timeline.Order {
        guard let order = Timeline.Order(rawValue: value) else { throw Fault(message: "sort: takes newest or oldest.") }
        return order
    }
}
