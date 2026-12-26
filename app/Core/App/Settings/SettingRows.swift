import Foundation

public struct SettingRows: Equatable, Sendable {
    public private(set) var all: [SettingRow] = []
    public private(set) var shortcutMap = ShortcutMap()
    private var uses: [String: KeyStatus] = [:]
    private var listed: Set<String>?
    private var pages: [String: SpotSettings] = [:]

    public init() {}

    init(_ rows: [SettingRow], taken: TakenKeys, spots: Set<String>? = nil) {
        all = rows
        listed = spots
        pages = Dictionary(grouping: rows.filter { !$0.isOfApp }, by: \.spot).mapValues { SpotSettings($0) }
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

    public func groups(in section: SettingsPage.Section) -> [SettingGroup] {
        let titles = rows(in: section).compactMap { if case .titled(let title) = $0.group { title } else { nil } }
        let named = titles.enumerated().filter { !titles.prefix($0.offset).contains($0.element) }.map(\.element)
        return ([nil] + named).map { title in
            SettingGroup(title: title, rows: rows(in: section).filter { $0.group == .titled(title) })
        }.filter { !$0.rows.isEmpty }
    }

    public static let appName = AppSetting.name

    public func settings(of spot: String) -> SpotSettings {
        pages[spot] ?? SpotSettings()
    }
}
