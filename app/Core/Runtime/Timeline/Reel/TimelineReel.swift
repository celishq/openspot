import Foundation
import Observation

@MainActor
@Observable
public final class TimelineReel {
    public static let about = [
        SettingsFact("Keeps what you and your spots copy", "doc.on.clipboard"),
        SettingsFact("Finds a copy by its words or its app", "magnifyingglass"),
        SettingsFact("Encrypts it with a key only this Mac has", "lock.shield"),
        SettingsFact("Opens with Touch ID", "touchid"),
    ]

    public static let span: TimeInterval = 7 * 24 * 3600
    static let behindLimit = 4
    static let recordLimit = 5000

    public private(set) var records: [TimelineRecord] = []
    public private(set) var selected: TimelineRecord?
    public private(set) var chosen: [TimelineRecord] = []
    public private(set) var focus: String?
    public private(set) var isLocked = false
    public private(set) var explains = false
    public private(set) var query = ""
    public private(set) var spot: String?
    public private(set) var spots: [String] = []
    public private(set) var looks: [String: TimelineSpotLook] = [:]
    public private(set) var window = DateInterval(start: .distantPast, duration: TimelineReel.span)
    public private(set) var sections: [TimelineSection] = []
    public private(set) var behind: [TimelineRecord] = []
    @ObservationIgnored private var all: [TimelineRecord] = []
    @ObservationIgnored private var choice = TimelineChoice()
    @ObservationIgnored private let timeline: Timeline
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private let allows: @MainActor (String) async -> Bool
    @ObservationIgnored private let unlocked: @MainActor () -> Void
    @ObservationIgnored private let spotOf: @MainActor (String) -> Spot?
    @ObservationIgnored var changed: @MainActor (String) -> Void = { _ in }

    public convenience init(runs: SpotRuns, allows: @escaping @MainActor (String) async -> Bool) {
        self.init(timeline: runs.timeline, clock: runs.clock, allows: allows, spotOf: { [weak runs] in runs?.byID[$0]?.spot }) { [weak runs] in runs?.timelineUnlocked() }
        runs.timelineReader = { [weak self] in self?.read() }
        changed = { [weak runs] spot in runs?.timelineChanged(spot, by: nil) }
    }

    init(timeline: Timeline, clock: RunClock, allows: @escaping @MainActor (String) async -> Bool, spotOf: @escaping @MainActor (String) -> Spot? = { _ in nil }, unlocked: @escaping @MainActor () -> Void) {
        self.timeline = timeline
        self.clock = clock
        self.allows = allows
        self.spotOf = spotOf
        self.unlocked = unlocked
    }

    public func read() {
        let now = clock.now()
        isLocked = timeline.isLocked(at: now)
        window = DateInterval(start: now.addingTimeInterval(-Self.span), end: now)
        guard !isLocked else { return take([]) }
        timeline.used(at: now)
        var query = Timeline.Query()
        query.span = window
        query.limit = Self.recordLimit
        query.shows = [Timeline.failureTag]
        take((timeline.list(query, at: now) ?? []).map(TimelineRecord.init))
    }

    public nonisolated var pictures: @Sendable (String) -> Data? {
        { [timeline, clock] id in
            guard !timeline.isLocked(at: clock.now()), let entry = timeline.entry(id), entry.forgotten == nil else { return nil }
            return timeline.picture(of: entry)
        }
    }

    public func open() async {
        read()
        explains = timeline.choices().hasExplained != true
        guard !explains else { return }
        await unlock()
    }

    public func endExplaining() async {
        timeline.explained(at: clock.now())
        explains = false
        await unlock()
    }

    public func unlock() async {
        guard isLocked, await allows("unlock your Timeline") else { return }
        timeline.unlock(at: clock.now())
        unlocked()
        read()
    }

    public func search(_ text: String) {
        guard text != query else { return }
        query = text
        show()
    }

    public func show(spot next: String?) {
        guard next != spot else { return }
        spot = next
        show()
    }

    public func select(_ id: String) {
        guard let record = records.first(where: { $0.id == id }), record != selected else { return }
        pick(record)
    }

    public func select(_ ids: Set<String>) {
        let next = records.filter { ids.contains($0.id) }
        guard !next.isEmpty, next != chosen else { return }
        pick(next)
    }

    public func delete(_ ids: Set<String>) {
        let now = clock.now()
        let spots = Set(ids.compactMap { timeline.forget($0, at: now)?.spot })
        spots.forEach(changed)
        read()
    }

    public func lock() {
        timeline.lock()
        read()
    }

    public func restore(_ ids: Set<String>) {
        let spots = Set(ids.compactMap { timeline.restore($0)?.spot })
        spots.forEach(changed)
        read()
    }

    public func step(by steps: Int) {
        choice.stepped(by: steps, in: records).map(take)
    }

    public func extend(by steps: Int) {
        choice.extended(by: steps, in: records).map(take)
    }

    public func value(of record: TimelineRecord) -> Pasted? {
        guard !timeline.isLocked(at: clock.now()) else { return nil }
        return timeline.entry(record.id)?.read()
    }

    public func copy(to board: any MacClipboard) throws -> Int {
        let values = chosen.compactMap(value(of:))
        guard let value = Pasted(joining: values) else { return 0 }
        try board.copy(value)
        return values.count
    }

    private func take(_ found: [TimelineRecord]) {
        all = found
        let ids = Array(Set(found.map(\.spot))).sorted()
        if ids != spots {
            spots = ids
            looks = Dictionary(uniqueKeysWithValues: ids.map { ($0, TimelineSpotLook(id: $0, spot: spotOf($0))) })
        }
        if let spot, !isLocked, !ids.contains(spot) { self.spot = nil }
        show()
    }

    private func pick(_ record: TimelineRecord?) {
        pick(record.map { [$0] } ?? [])
    }

    private func pick(_ next: [TimelineRecord]) {
        take(TimelineChoice(ids: next.map(\.id)))
    }

    private func take(_ next: TimelineChoice) {
        choice = next
        let picked = records.filter { next.ids.contains($0.id) }
        if picked != chosen { chosen = picked }
        selected = picked.first
        if focus != next.focus { focus = next.focus }
        let index = picked.first.flatMap { record in records.firstIndex { $0.id == record.id } }
        let after = index.map { Array(records.dropFirst($0 + 1).prefix(Self.behindLimit)) } ?? []
        if after != behind { behind = after }
    }

    private func show() {
        let words = query.trimmingCharacters(in: .whitespaces)
        let shown = all.filter { record in
            spot.map { record.spot == $0 } != false
                && (words.isEmpty || record.kind != .secret && record.text.localizedCaseInsensitiveContains(words) || record.title.localizedCaseInsensitiveContains(words) || record.app.localizedCaseInsensitiveContains(words))
        }
        if shown != records { records = shown }
        let now = window.end
        var grouped: [TimelineSection] = []
        for record in shown {
            let title = Self.title(of: record.at, at: now)
            if grouped.last?.title == title {
                grouped[grouped.count - 1] = TimelineSection(title: title, records: grouped[grouped.count - 1].records + [record])
            } else {
                grouped.append(TimelineSection(title: title, records: [record]))
            }
        }
        if grouped != sections { sections = grouped }
        let kept = shown.filter { record in chosen.contains { $0.id == record.id } }
        if kept.isEmpty { pick(shown.first) } else { pick(kept) }
    }

    public static func title(of date: Date, at now: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}
