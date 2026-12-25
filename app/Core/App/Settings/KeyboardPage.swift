import Foundation

public struct KeyboardPage: Equatable, Sendable {
    public struct SpotKeys: Identifiable, Equatable, Sendable {
        public let id: String
        public let title: String
        public let keys: [SettingRow]
    }

    public private(set) var app: [SettingRow] = []
    public private(set) var panel: [SettingRow] = []
    public private(set) var spots: [SpotKeys] = []
    public private(set) var unset: [SettingRow] = []

    public init() {}

    init(rows: SettingRows, spots standings: SpotStandings, target: String?, isSet: (SettingRow) -> Bool) {
        let ofApp = rows.all.filter { $0.isSpotKey && rows.page(of: $0) == .top(.keyboard) }
        app = rows.rows(in: .keyboard) + ofApp.filter { $0.item == target || isSet($0) }
        panel = rows.panelShortcuts
        let keys = Dictionary(grouping: rows.all.filter { $0.isSpotKey && rows.page(of: $0) != .top(.keyboard) }, by: \.spot)
        for standing in standings.all {
            let own = keys[standing.id] ?? []
            let set = own.filter(isSet)
            if !set.isEmpty { spots.append(SpotKeys(id: standing.id, title: standing.title, keys: set)) }
            unset += own.filter { !isSet($0) }
        }
    }
}
