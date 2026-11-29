import Foundation

extension Timeline {
    func groups(_ base: Query, before end: Date, each: Int, at now: Date) -> [TimelineGroup] {
        var query = base
        let older = DateInterval(start: .distantPast, end: end)
        query.span = query.span.map { $0.intersection(with: older) ?? DateInterval(start: end, duration: 0) } ?? older
        query.after = nil
        query.limit = nil
        return TimelineGroup.groups(of: list(query, at: now) ?? [], at: now, each: each)
    }
}
