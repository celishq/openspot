import Foundation

public struct SettingRows: Equatable, Sendable {
    public private(set) var all: [SettingRow] = []
    public private(set) var shortcutMap = ShortcutMap()
    private var uses: [String: KeyStatus] = [:]

    public init() {}

    init(_ rows: [SettingRow], system: [TakenKey] = [], spots: Set<String>? = nil) {
        all = rows
        let taken = TakenKeys(rows, system: system)
        for key in taken.all {
            guard let item = key.item, let use = taken.status(of: key.trigger, by: item) else { continue }
            uses[item] = use
        }
        shortcutMap = ShortcutMap(rows.filter { $0.isOfApp || spots?.contains($0.spot) != false }, taken: taken)
    }

    public func clash(of item: String) -> String? {
        uses[item].flatMap { $0.isTaken ? "Also \($0.words)" : nil }
    }

    public func keyNote(of item: String) -> String? {
        clash(of: item) ?? uses[item].map { $0.words.prefix(1).uppercased() + $0.words.dropFirst() }
    }

    public func row(_ item: String) -> SettingRow? {
        all.first { $0.item == item }
    }

    public var panelShortcuts: [SettingRow] {
        all.filter(\.isPanelShortcut)
    }

    public func rows(of spot: String) -> [SettingRow] {
        all.filter { $0.spot == spot }
    }

    public func rows(in section: SettingsPage.Section) -> [SettingRow] {
        all.filter { $0.spot == ReservedSetting.appSpot && $0.section == section }
    }

    public func singleRows(in section: SettingsPage.Section) -> [SettingRow] {
        let defaults = Set(rows(in: section).flatMap(defaults(of:)).map(\.item))
        return rows(in: section).filter { $0.kind != .list && !defaults.contains($0.item) }
    }

    public func defaults(of list: SettingRow) -> [SettingRow] {
        guard list.isOfApp else { return [] }
        return (AppSetting(rawValue: list.key)?.defaults ?? []).compactMap { row(SettingRow.item($0.rawValue, of: list.spot)) }
    }


    public static let ownGroup = "Settings"
    public static let appName = AppSetting.name

    public func ownRows(of spot: String) -> [SettingRow] {
        let own: Set<SettingRow.Kind> = [.field, .text, .secret, .choice, .toggle, .files, .list, .form, .items]
        return rows(of: spot).filter { row in own.contains(row.kind) && !SpotPlace.tiles.contains { $0.key == row.key } }
    }

    public func ownGroups(of spot: String) -> [[SettingRow]] {
        ownRows(of: spot).reduce(into: []) { groups, row in
            if row.kind != .items, let last = groups.last?.last, last.kind != .items {
                groups[groups.count - 1].append(row)
            } else {
                groups.append([row])
            }
        }
    }

    public func actionRows(of spot: String) -> [SettingRow] {
        rows(of: spot).filter(\.isChangeable)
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
        let commands = all.filter { $0.kind == .key && !$0.isChangeable && !taken.contains($0.item) }.map { SpotOpenRow(place: nil, title: $0.title, key: $0, toggle: nil) }
        return panel + places + commands
    }
}
