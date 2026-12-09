import Foundation

public struct SettingRows: Equatable, Sendable {
    public struct Group: Identifiable, Equatable, Sendable {
        public let id: String
        public let rows: [SettingRow]
    }

    public private(set) var all: [SettingRow] = []
    public private(set) var clashing: Set<String> = []
    public private(set) var keyMap = KeyMap()
    private var clashes: [[SettingRow]] = []

    public init() {}

    init(_ rows: [SettingRow]) {
        all = rows
        let keyed = rows.filter { $0.kind == .key && !($0.value ?? "").isEmpty }
        clashes = Dictionary(grouping: keyed) { Self.normal($0.value ?? "") }.values.filter { $0.count > 1 }.sorted { ($0[0].value ?? "") < ($1[0].value ?? "") }
        clashing = Set(clashes.flatMap { $0.map(\.item) })
        keyMap = KeyMap(rows)
    }

    public func clash(of item: String) -> String? {
        let others = clashes.first { $0.contains { $0.item == item } }?.filter { $0.item != item } ?? []
        return others.isEmpty ? nil : "Also " + others.map { "\($0.name) · \($0.title)" }.joined(separator: ", ")
    }

    private static func normal(_ key: String) -> String {
        let words = key.lowercased().split(separator: "+").map(String.init)
        return (words.dropLast().sorted() + words.suffix(1)).joined(separator: "+")
    }

    public func row(_ item: String) -> SettingRow? {
        all.first { $0.item == item }
    }

    public func rows(of spot: String) -> [SettingRow] {
        all.filter { $0.spot == spot }
    }

    public func rows(in section: SettingsPage.Section) -> [SettingRow] {
        all.filter { $0.spot == ReservedSetting.appSpot && $0.section == section }
    }

    public func groups(in section: SettingsPage.Section) -> [Group] {
        let rows = rows(in: section)
        let named = { (row: SettingRow) in AppSetting(rawValue: row.key)?.group }
        return [Group(id: "", rows: rows.filter { named($0) == nil }), Group(id: AppSetting.developerGroup, rows: rows.filter { named($0) == AppSetting.developerGroup })]
            .filter { !$0.rows.isEmpty }
    }

    public static let placesGroup = "Where It Shows"
    public static let ownGroup = "Settings"
    public static let keysGroup = "Shortcuts"
    public static let appName = AppSetting.name
    public static let developerGroup = AppSetting.developerGroup

    public func ownRows(of spot: String) -> [SettingRow] {
        groups(of: spot).first { $0.id == Self.ownGroup }?.rows ?? []
    }

    public func openRows(of spot: String, hasPanel: Bool) -> [SpotOpenRow] {
        let all = rows(of: spot)
        let open = all.first { $0.kind == .key && $0.key == GlobalKey.Act.open.setting }
        let panel = hasPanel ? [SpotOpenRow(place: .panel, title: SpotPlace.panel.name, key: open, toggle: nil)] : []
        let places = SpotPlace.tiles.compactMap { place in
            all.first { $0.key == place.key }.map { row in
                SpotOpenRow(place: place, title: place.name, key: row.kind == .key ? row : nil, toggle: row.kind == .key ? nil : row)
            }
        }
        let taken = Set((panel + places).compactMap { $0.key?.item })
        let commands = all.filter { $0.kind == .key && !taken.contains($0.item) }.map { SpotOpenRow(place: nil, title: $0.title, key: $0, toggle: nil) }
        return panel + places + commands
    }

    public func groups(of spot: String) -> [Group] {
        let all = rows(of: spot)
        let rows = all.filter { place in !SpotPlace.tiles.contains { $0.key == place.key } }
        let places = SpotPlace.tiles.compactMap { place in all.first { $0.key == place.key } }
        let own: Set<SettingRow.Kind> = [.field, .text, .secret, .choice, .toggle, .files, .list, .form]
        return [
            Group(id: Self.ownGroup, rows: rows.filter { own.contains($0.kind) }),
            Group(id: Self.placesGroup, rows: places),
            Group(id: Self.keysGroup, rows: rows.filter { $0.kind == .key }),
        ].filter { !$0.rows.isEmpty }
    }
}
