import OpenspotCore
import SwiftUI

struct SettingsAccessMark: View {
    let status: AccessStatus
    var showsAllowed = true

    var body: some View {
        if status == .unread {
            SettingsWaitMark()
        } else if showsAllowed || status != .allowed {
            Text(status.word).foregroundStyle(SpotTheme.settings(status))
        }
    }
}
