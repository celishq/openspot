import Foundation

public struct SettingRows: Equatable, Sendable {
    public struct Group: Identifiable, Equatable, Sendable {
        public let id: String
        public let rows: [SettingRow]
    }

    public private(set) var all: [SettingRow] = []
    public private(set) var clashing: Set<String> = []
    private var clashes: [[SettingRow]] = []

    public init() {}

    init(_ rows: [SettingRow]) {
        all = rows
        let keyed = rows.filter { $0.kind == .key && !($0.value ?? "").isEmpty }
        clashes = Dictionary(grouping: keyed) { Self.normal($0.value ?? "") }.values.filter { $0.count > 1 }.sorted { ($0[0].value ?? "") < ($1[0].value ?? "") }
        clashing = Set(clashes.flatMap { $0.map(\.item) })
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

    public static let placesGroup = "Where It Shows"
    public static let ownGroup = "Settings"

    public func groups(of spot: String) -> [Group] {
        let all = rows(of: spot)
        let rows = all.filter { place in !SpotPlace.tiles.contains { $0.key == place.key } }
        let places = SpotPlace.tiles.compactMap { place in all.first { $0.key == place.key } }
        let kinds: [(String, Set<SettingRow.Kind>)] = [("Shortcuts", [.key]), (Self.ownGroup, [.field, .text, .secret, .choice, .toggle, .files, .list, .form])]
        let groups = kinds.map { title, kinds in Group(id: title, rows: rows.filter { kinds.contains($0.kind) }) }.filter { !$0.rows.isEmpty }
        let ordered = groups.sorted { first, second in rows.firstIndex { $0.key == first.rows[0].key } ?? 0 < rows.firstIndex { $0.key == second.rows[0].key } ?? 0 }
        return (ordered + [Group(id: Self.placesGroup, rows: places)]).filter { !$0.rows.isEmpty }
    }
}
