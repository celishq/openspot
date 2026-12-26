import Foundation

public struct SettingRows: Equatable, Sendable {
    public private(set) var all: [SettingRow] = []
    public private(set) var shortcutMap = ShortcutMap()
    private var uses: [String: KeyStatus] = [:]
    private var listed: Set<String>?

    public init() {}

    init(_ rows: [SettingRow], taken: TakenKeys, spots: Set<String>? = nil) {
        all = rows
        listed = spots
        for key in taken.all {
            guard let item = key.item, let use = taken.status(of: key.trigger, by: item) else { continue }
            uses[item] = use
        }
        shortcutMap = ShortcutMap(rows.filter { $0.isOfApp || isListed($0.spot) }, taken: taken)
    }

    private func isListed(_ spot: String) -> Bool {
        listed?.contains(spot) != false
    }

    func page(of row: SettingRow) -> SettingsPage? {
        if row.isOfApp { return .top(row.section ?? .general) }
        if isListed(row.spot) { return .spotOf(row.spot) }
        return row.kind == .key ? .top(.keyboard) : nil
    }

    var shown: [SettingRow] {
        all.filter { page(of: $0) != nil }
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


    public static let ownGroup = "Settings"
    public static let appName = AppSetting.name

    public func ownRows(of spot: String) -> [SettingRow] {
        rows(of: spot).filter { $0.group == .own }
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
        rows(of: spot).filter { $0.group == .action }
    }

    public func aliasRow(of spot: String) -> SettingRow? {
        rows(of: spot).first { $0.group == .alias }
    }

    public func useRow(of spot: String) -> SettingRow? {
        rows(of: spot).first { $0.group == .use }
    }

    public func reachRows(of spot: String) -> [SettingRow] {
        rows(of: spot).filter { $0.group == .reach }
    }

    public func placeRows(of spot: String, hasPanel: Bool) -> [SpotPlaceRow] {
        (hasPanel ? [.panel] : []) + toggles(of: spot) { !$0.isInSearch }
    }

    public func searchRows(of spot: String) -> [SpotPlaceRow] {
        toggles(of: spot, where: \.isInSearch)
    }

    public func shortcutRows(of spot: String) -> [SettingRow] {
        let rows = rows(of: spot)
        return rows.filter { $0.opens(.open) } + rows.filter { $0.group == .place(.float) } + rows.filter { $0.group == .command && !$0.opens(.open) }
    }

    private func toggles(of spot: String, where isListed: (SpotPlace) -> Bool) -> [SpotPlaceRow] {
        let rows = rows(of: spot)
        return SpotPlace.tiles.filter { $0.isToggle && isListed($0) }.compactMap { place in
            rows.first { $0.group == .place(place) }.map { .place(place, toggle: $0) }
        }
    }
}
