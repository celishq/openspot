import Foundation

public struct TakenKeys: Equatable, Sendable {
    public let all: [TakenKey]
    private let byTrigger: [Trigger: [TakenKey]]
    private let byItem: [String: TakenKey]
    private let shared: SharedKeys

    init(in scan: ScanResult, by config: Config, system: [TakenKey]) {
        let rows = SettingCalls.appRows(config, flags: [:]) + scan.live.scripts.compactMap(\.rows).flatMap { $0.rows(in: config, secrets: [:]) }
        self.init(rows, system: system, shared: scan.shared(config.keys))
    }

    init(_ rows: [SettingRow] = [], system: [TakenKey] = [], shared: SharedKeys = SharedKeys()) {
        all = rows.compactMap(TakenKey.init) + system
        byTrigger = Dictionary(grouping: all, by: \.trigger)
        byItem = Dictionary(all.compactMap { key in key.item.map { ($0, key) } }, uniquingKeysWith: { first, _ in first })
        self.shared = shared
    }

    func keys(at trigger: Trigger) -> [TakenKey] {
        byTrigger[trigger] ?? []
    }

    func key(of item: String) -> TakenKey? {
        byItem[item]
    }

    func status(of trigger: Trigger, by item: String?) -> KeyStatus? {
        let others = keys(at: trigger).filter { $0.item == nil || $0.item != item }
        guard !others.isEmpty else { return nil }
        let turns = item.map { shared.turns(of: $0, at: trigger).map(\.item) } ?? []
        let clashes = others.filter { other in !turns.contains { $0 == other.item } }
        return clashes.isEmpty
            ? KeyStatus(words: "takes turns with \(others.map(\.title).joined(separator: ", "))")
            : KeyStatus(words: clashes.map(\.use).joined(separator: ", "), isTaken: true)
    }
}
