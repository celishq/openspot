import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var notifications: some View {
        let rows = settings.notifications
        if !rows.isEmpty {
            group(SpotSettings.Part.notifications.title) { lines(rows) { settingLine($0) } }
        }
    }
}
