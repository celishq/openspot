import Foundation

public struct TakenKeys: Equatable, Sendable {
    public let all: [TakenKey]
    private let byTrigger: [Trigger: [TakenKey]]

    init(_ rows: [SettingRow] = [], system: [TakenKey] = []) {
        all = rows.compactMap(TakenKey.init) + system
        byTrigger = Dictionary(grouping: all, by: \.trigger)
    }

    func uses(of trigger: Trigger, except item: String?) -> String? {
        let others = (byTrigger[trigger] ?? []).filter { $0.item == nil || $0.item != item }
        return others.isEmpty ? nil : others.map(\.use).joined(separator: ", ")
    }
}
