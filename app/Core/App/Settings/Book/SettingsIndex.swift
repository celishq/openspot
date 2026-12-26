import Foundation

public struct SettingsIndex: Sendable {
    private var rows = SearchList<FoundSetting>()

    public init() {}

    init(rows: SettingRows) {
        let found = rows.all.compactMap { row in rows.page(of: row).map { FoundSetting(row: row, page: $0) } }
        self.rows = SearchList(found) { SearchText(title: $0.row.title, subtitle: $0.row.detail, keywords: $0.row.kind == .key ? ["shortcut", "key"] : []) }
    }

    func rows(matching query: SearchQuery, count: Int) -> (rows: [FoundSetting], total: Int) {
        let found = rows.best(query, count: count)
        return (found.elements, found.total)
    }
}
