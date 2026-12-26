import OpenspotCore
import SwiftUI

extension HubSpotPage {
    var own: some View {
        ForEach(settings.own) { part in
            group(part.title) {
                lines(part.rows) { row in
                    if row.kind == .items {
                        SettingItemsView(model: model, row: row, items: book.settingItems[row.item])
                    } else {
                        settingLine(row)
                    }
                }
            }
        }
    }
}
