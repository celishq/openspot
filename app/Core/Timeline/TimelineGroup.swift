import Foundation

struct TimelineGroup: Equatable, Sendable {
    struct Count: Equatable, Sendable {
        let id: String
        let count: Int
    }

    let span: TimelineSpan
    let count: Int
    let sessions: Int
    let spots: [Count]
    let icons: [String]
    let entries: [TimelineEntry]

    static let iconLimit = 3

    static func groups(of entries: [TimelineEntry], at now: Date, each: Int, parts: DayParts = DayParts()) -> [TimelineGroup] {
        let calendar = TimelineSpan.calendar
        let today = calendar.startOfDay(for: now)
        let week = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        var spans: [TimelineSpan] = []
        var held: [TimelineSpan: [TimelineEntry]] = [:]
        for entry in entries.sorted(by: { $0.at > $1.at }) {
            let size: TimelineSpan.Size = entry.at >= today ? .part : entry.at >= week ? .day : .week
            let span = TimelineSpan(size: size, holding: entry.at, parts: parts)
            if held[span] == nil { spans.append(span) }
            held[span, default: []].append(entry)
        }
        return spans.map { span in
            let found = held[span] ?? []
            return TimelineGroup(
                span: span, count: found.count, sessions: found.count { $0.session != nil },
                spots: ranked(found.map(\.spot)).map { Count(id: $0.0, count: $0.1) },
                icons: ranked(found.compactMap(\.icon)).prefix(iconLimit).map(\.0),
                entries: Array(found.prefix(each))
            )
        }
    }

    private static func ranked(_ words: [String]) -> [(String, Int)] {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for word in words {
            if counts[word] == nil { order.append(word) }
            counts[word, default: 0] += 1
        }
        return order.map { ($0, counts[$0] ?? 0) }.sorted { $0.1 > $1.1 }
    }

    var block: String {
        var fields = [TextBlock.Field(key: "group", value: span.word), .init(key: "size", value: "\(span.size)"), .init(key: "at", value: TimelineEntry.format(span.start)), .init(key: "count", value: String(count))]
        if sessions > 0 { fields.append(.init(key: "sessions", value: String(sessions))) }
        fields += spots.map { .init(key: "spot", value: "\($0.id):\($0.count)") }
        fields += icons.map { .init(key: "icon", value: $0) }
        return TextBlock(fields: fields).text
    }
}
