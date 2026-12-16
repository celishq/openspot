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
            let listed = Set(book.spots.all.map(\.id))
            let own = book.rows.all.filter { $0.isSpotKey && !listed.contains($0.spot) && book.value(of: $0) != .unset }
            group(SettingRows.appName) {
                lines(book.rows.rows(in: .keyboard)) { mappedLine($0) }
                lines(own) { mappedLine($0, isOutOfSpot: true) }
            }
            group("In the Panel") {
                lines(book.rows.panelShortcuts) { panelLine($0) }
                lines(KeyMeaning.listed) { meaning in
                    HStack {
                        Text(meaning.title ?? "")
                        Spacer(minLength: SpotTokens.pageTrailingGap)
                        Text(meaning.label).font(SpotType.pageCap).foregroundStyle(.secondary)
                    }
                }
            }
            let keys = book.spots.all.map { standing in (standing, book.rows.rows(of: standing.id).filter { $0.kind == .key && !$0.isPanelShortcut }) }
            ForEach(keys.filter { $0.1.contains { book.value(of: $0) != .unset } }, id: \.0.id) { standing, rows in
                group(standing.title) { lines(rows.filter { book.value(of: $0) != .unset }) { mappedLine($0) } }
            }
            let unset = keys.flatMap { $0.1.filter { book.value(of: $0) == .unset } }
            if !unset.isEmpty {
                folding("Not Set", unset, isFolded: $isUnsetFolded) { keyLine($0, isOutOfSpot: true) }
            }
        }
    }

    private func panelLine(_ row: SettingRow) -> some View {
        mapped(row, HStack(spacing: SpotTokens.pageValueGap) {
            rowTile(row)
            titled(row.name, book.rows.keyNote(of: row.item) ?? "")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            keycaps(row)
        }
        .settingsTarget(row.item, of: book))
    }

    private func mappedLine(_ row: SettingRow, isOutOfSpot: Bool = false) -> some View {
        mapped(row, keyLine(row, isOutOfSpot: isOutOfSpot))
    }

    private func mapped(_ row: SettingRow, _ line: some View) -> some View {
        line.modifier(PointedRow(isPointed: { [book] in book.keyboard.row == row.item }, point: { [book] isOver in
            if isOver { book.keyboard.enter(row: row.item) } else { book.keyboard.leave(row: row.item) }
        }))
    }

    func sectionPage(_ section: SettingsPage.Section) -> some View {
        Group {
            title(of: section)
            group(nil) { lines(book.rows.rows(in: section)) { settingLine($0) } }
            if section == .general { allHiddenGroup }
        }
    }
}

extension View {
    func settingsTarget(_ item: String, of book: SettingsBook) -> some View {
        listRowBackground(book.target == item ? Color.accentColor.opacity(SpotTheme.settingsTarget) : nil)
            .id(item)
    }
}
