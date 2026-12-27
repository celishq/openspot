import Foundation

struct RunGrants {
    var schedule: SpotSchedule
    var unreviewed: Set<String> = []
    private(set) var held: Set<String> = []
    private var askedSchedules: Set<String> = []
    private var askedJoins: Set<String> = []

    init(file: URL?) {
        schedule = SpotSchedule(file: file)
    }

    func mayRunAlone(_ id: String) -> Bool {
        !unreviewed.contains(id) || schedule.isAllowed(id)
    }

    mutating func allow(_ key: String, at time: Date) {
        schedule.readOnce()
        schedule.allow(key, at: time)
        schedule.write()
    }

    mutating func hold(_ ids: some Sequence<String>) {
        held.formUnion(ids)
    }

    mutating func takeHeld() -> [String] {
        defer { held = [] }
        return held.sorted()
    }

    mutating func asksForSchedule(of id: String) -> Bool {
        askedSchedules.insert(id).inserted
    }

    mutating func asksForJoin(_ key: String) -> Bool {
        askedJoins.insert(key).inserted
    }
}
