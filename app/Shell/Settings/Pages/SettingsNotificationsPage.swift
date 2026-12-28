import OpenspotCore
import SwiftUI

struct SettingsNotificationsPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        ForEach(book.rows.groups(in: .notifications)) { part in
            group(part.title) { lines(part.rows) { settingLine($0) } }
        }
    }
}
