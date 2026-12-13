import OpenspotCore
import SwiftUI

struct SettingsSpotMark: View {
    let readiness: SpotReadiness

    var body: some View {
        if readiness == .unread {
            SettingsWaitMark()
        } else if readiness.lacks {
            Circle().fill(SpotTheme.settingsLate).frame(width: SpotTokens.pageDot, height: SpotTokens.pageDot)
            Text(readiness.word)
        }
    }
}
