import Foundation

public struct TakenKeys: Equatable, Sendable {
    public let all: [TakenKey]
    private let byTrigger: [Trigger: [TakenKey]]
    private let turns: [String: String]

    init(_ rows: [SettingRow] = [], system: [TakenKey] = []) {
        all = rows.compactMap(TakenKey.init) + system
        byTrigger = Dictionary(grouping: all, by: \.trigger)
        turns = Dictionary(rows.filter { $0.turns == true }.map { ($0.item, $0.spot) }) { first, _ in first }
    }

    func use(of trigger: Trigger, by item: String?) -> KeyUse? {
        let others = (byTrigger[trigger] ?? []).filter { $0.item == nil || $0.item != item }
        guard !others.isEmpty else { return nil }
        let clashes = others.filter { !takesTurns($0, with: item) }
        return clashes.isEmpty
            ? KeyUse(words: "takes turns with \(others.map(\.title).joined(separator: ", "))", isClash: false)
            : KeyUse(words: clashes.map(\.use).joined(separator: ", "), isClash: true)
    }

    private func takesTurns(_ key: TakenKey, with item: String?) -> Bool {
        guard let item, let spot = turns[item], let other = key.item else { return false }
        return turns[other] == spot
    }
}
