import Foundation

extension Timeline {
    func groups(_ base: Query, before end: Date, each: Int, at now: Date) -> [TimelineGroup] {
        var query = base
        query.narrow(to: DateInterval(start: .distantPast, end: end))
        query.after = nil
        query.limit = nil
        return TimelineGroup.groups(of: list(query, at: now) ?? [], at: now, each: each, parts: query.parts)
    }
}
