struct SharedKeys: Equatable, Sendable {
    let all: [GlobalKey]
    let held: [GlobalKey]
    private let turning: [[String]]

    init(_ keys: [GlobalKey] = [], turning: [[String]] = []) {
        all = keys
        self.turning = turning
        var kept: [GlobalKey] = []
        for key in keys {
            let turns = Self.turns(of: key.item, at: key.trigger, among: kept, turning)
            if turns.isEmpty { kept.append(key) }
        }
        held = kept
    }

    func turns(of item: String, at trigger: Trigger) -> [GlobalKey] {
        Self.turns(of: item, at: trigger, among: all, turning)
    }

    private static func turns(of item: String, at trigger: Trigger, among keys: [GlobalKey], _ turning: [[String]]) -> [GlobalKey] {
        guard let items = turning.first(where: { $0.contains(item) }) else { return [] }
        return items.compactMap { item in keys.first { $0.trigger == trigger && $0.item == item } }
    }
}
