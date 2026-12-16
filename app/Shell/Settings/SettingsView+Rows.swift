import OpenspotCore
import SwiftUI

extension SettingsView {
    var needsYou: some View {
        let waiting = book.spots.waiting
        return Group {
            if waiting.isEmpty {
                empty("checkmark.circle", "Nothing Needs You", "Each spot has the permissions and the settings it needs.")
            } else {
                group(waiting.count == 1 ? "1 spot needs you" : "\(waiting.count) spots need you") {
                    lines(waiting) { standing in
                        row(open: .spotOf(standing.id)) {
                            SettingsSpotIcon(spot: standing.spot, side: SpotTokens.pageRowTile)
                            titled(standing.title, standing.lack)
                            Spacer(minLength: SpotTokens.pageTrailingGap)
                            fix(standing)
                        }
                    }
                }
            }
        }
    }

    var keyboardPage: some View {
        Group {
            title(of: .keyboard)
            bare { SettingsKeyboardMap(map: book.rows.shortcutMap, book: book) }
            group(SettingRows.appName) { lines(book.rows.rows(in: .keyboard)) { mappedLine($0) } }
            let keys = book.spots.all.map { standing in (standing, book.rows.rows(of: standing.id).filter { $0.kind == .key }) }
            ForEach(keys.filter { $0.1.contains { book.value(of: $0) != .unset } }, id: \.0.id) { standing, rows in
                group(standing.title) { lines(rows.filter { book.value(of: $0) != .unset }) { mappedLine($0) } }
            }
            let unset = keys.flatMap { $0.1.filter { book.value(of: $0) == .unset } }
            if !unset.isEmpty {
                folding("Not Set", unset, isFolded: $isUnsetFolded) { keyLine($0, isOutOfSpot: true) }
            }
        }
    }

    private func mappedLine(_ row: SettingRow) -> some View {
        keyLine(row).modifier(PointedRow(isPointed: { [book] in book.keyboard.row == row.item }, point: { [book] isOver in
            if isOver { book.keyboard.enter(row: row.item) } else { book.keyboard.leave(row: row.item) }
        }))
    }

    func sectionPage(_ section: SettingsPage.Section) -> some View {
        Group {
            title(of: section)
            group(nil) { lines(book.rows.rows(in: section)) { settingLine($0) } }
        }
    }
}

extension View {
    func settingsTarget(_ item: String, of book: SettingsBook) -> some View {
        listRowBackground(book.target == item ? Color.accentColor.opacity(SpotTheme.settingsTarget) : nil)
            .id(item)
    }
}
