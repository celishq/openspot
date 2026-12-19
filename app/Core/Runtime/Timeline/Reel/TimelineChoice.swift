import Foundation

struct TimelineChoice: Equatable, Sendable {
    private(set) var ids: [String] = []
    private(set) var anchor: String?
    private(set) var focus: String?

    init(ids: [String] = []) {
        self.ids = ids
        anchor = ids.first
        focus = ids.first
    }

    func stepped(by steps: Int, in records: [TimelineRecord]) -> TimelineChoice? {
        guard !records.isEmpty else { return nil }
        return TimelineChoice(ids: [records[moved(by: steps, in: records)].id])
    }

    func extended(by steps: Int, in records: [TimelineRecord]) -> TimelineChoice? {
        guard !records.isEmpty else { return nil }
        let start = Self.index(of: anchor, in: records)
        let end = moved(by: steps, in: records)
        var next = TimelineChoice(ids: records[min(start, end)...max(start, end)].map(\.id))
        next.anchor = records[start].id
        next.focus = records[end].id
        return next
    }

    private func moved(by steps: Int, in records: [TimelineRecord]) -> Int {
        min(max(Self.index(of: focus, in: records) + steps, 0), records.count - 1)
    }

    private static func index(of id: String?, in records: [TimelineRecord]) -> Int {
        id.flatMap { id in records.firstIndex { $0.id == id } } ?? 0
    }
}
