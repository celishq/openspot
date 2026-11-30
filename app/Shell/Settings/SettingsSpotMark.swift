import OpenspotCore
import SwiftUI

struct SettingsSpotMark: View {
    let readiness: SpotReadiness
    var isWorded = false

    var body: some View {
        if readiness == .unread {
            SettingsWaitMark()
        } else if readiness.lacks {
            Circle().fill(SpotTheme.settingsLate).frame(width: SpotTokens.settingsDot, height: SpotTokens.settingsDot)
            if isWorded { Text(readiness.word) }
        }
    }
}
