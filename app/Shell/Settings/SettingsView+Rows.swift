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
                            SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsRowTile)
                            titled(standing.title, standing.lack)
                            Spacer(minLength: SpotTokens.settingsTrailingGap)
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
            if !book.rows.keyMap.marks.isEmpty {
                bare { SettingsKeyboardMap(map: book.rows.keyMap, book: book) }
            }
            group(SettingRows.appName) { lines(book.rows.rows(in: .keyboard)) { keyLine($0) } }
            let keys = book.shownSpots.map { standing in (standing, book.rows.rows(of: standing.id).filter { $0.kind == .key }) }
            ForEach(keys.filter { $0.1.contains { book.value(of: $0) != .unset } }, id: \.0.id) { standing, rows in
                group(standing.title) { lines(rows.filter { book.value(of: $0) != .unset }) { keyLine($0) } }
            }
            let unset = keys.flatMap { $0.1.filter { book.value(of: $0) == .unset } }
            if !unset.isEmpty {
                folding("Not Set", unset, isFolded: $isUnsetFolded) { keyLine($0, isOutOfSpot: true) }
            }
        }
    }

    func sectionPage(_ section: SettingsPage.Section) -> some View {
        Group {
            title(of: section)
            ForEach(book.rows.groups(in: section)) { rows in
                if rows.id == SettingRows.developerGroup {
                    let isOpen = Binding(get: { isDeveloperOpen || rows.rows.contains { $0.item == book.target } }, set: { isDeveloperOpen = $0 })
                    disclosed(rows.id, isOpen: isOpen) { lines(rows.rows) { settingLine($0) } }
                } else {
                    group(rows.id.isEmpty ? nil : rows.id) { lines(rows.rows) { settingLine($0) } }
                }
            }
        }
    }
}

extension View {
    func settingsTarget(_ item: String, of book: SettingsBook) -> some View {
        listRowBackground(book.target == item ? Color.accentColor.opacity(SpotTheme.settingsTarget) : nil)
            .id(item)
    }
}
