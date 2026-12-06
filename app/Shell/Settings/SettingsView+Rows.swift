import OpenspotCore
import SwiftUI

extension SettingsView {
    var needsYou: some View {
        let waiting = book.spots.waiting
        return Group {
            if waiting.isEmpty {
                empty("checkmark.circle", "Nothing Needs You", "Each spot has the access and the settings it needs.")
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
            group(SettingRows.appName) { lines(book.rows.rows(in: .keyboard)) { keyLine($0) } }
            ForEach(book.shownSpots) { standing in
                let keys = book.rows.rows(of: standing.id).filter { $0.kind == .key }
                if !keys.isEmpty {
                    group(standing.title) { lines(keys) { keyLine($0) } }
                }
            }
        }
    }

    func sectionPage(_ section: SettingsPage.Section, rowsTitle: String? = nil, @ViewBuilder top: () -> some View = { EmptyView() }) -> some View {
        Group {
            title(of: section)
            top()
            ForEach(book.rows.groups(in: section)) { rows in
                if rows.id == SettingRows.developerGroup {
                    let isOpen = Binding(get: { isDeveloperOpen || rows.rows.contains { $0.item == book.target } }, set: { isDeveloperOpen = $0 })
                    disclosed(rows.id, isOpen: isOpen) { lines(rows.rows) { settingLine($0) } }
                } else {
                    group(rows.id.isEmpty ? rowsTitle : rows.id) { lines(rows.rows) { settingLine($0) } }
                }
            }
        }
    }
}
