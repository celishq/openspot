import OpenspotCore
import SwiftUI

struct SettingsKeyboardPage: SettingsPageView {
    let model: SpotsModel
    @State private var isUnsetFolded = true

    var body: some View {
        let page = book.keyboardPage
        return Group {
            title(of: .keyboard)
            bare { SettingsKeyboardMap(map: book.rows.shortcutMap, book: book) }
            group(SettingRows.appName) {
                lines(page.app) { mappedLine($0, isOutOfSpot: !$0.isOfApp) }
            }
            group("In the Panel") {
                lines(page.panel) { panelLine($0) }
                lines(KeyMeaning.listed) { meaning in
                    HStack {
                        Text(meaning.title ?? "")
                        Spacer(minLength: SpotTokens.pageTrailingGap)
                        Text(meaning.label).font(SpotType.pageCap).foregroundStyle(.secondary)
                    }
                }
            }
            ForEach(page.spots) { spot in
                group(spot.title) { lines(spot.keys) { mappedLine($0) } }
            }
            if !page.unset.isEmpty {
                folding("Not Set", page.unset, isFolded: $isUnsetFolded) { keyLine($0, isOutOfSpot: true) }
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
}
