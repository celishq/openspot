import Foundation

public struct SettingsIndex: Sendable {
    private var rows = SearchList<SettingRow>()

    public init() {}

    init(rows: [SettingRow]) {
        self.rows = SearchList(rows) { SearchText(title: $0.title, subtitle: $0.detail, keywords: $0.kind == .key ? ["shortcut", "key"] : []) }
    }

    func rows(matching query: SearchQuery, count: Int) -> (rows: [SettingRow], total: Int) {
        let found = rows.best(query, count: count)
        return (found.elements, found.total)
    }
}
