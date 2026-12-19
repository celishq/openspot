import OpenspotCore
import SwiftUI

struct TimelineLock: View {
    let unlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.dialogGap) {
            DialogHead(title: "This Timeline is locked.", line: "Use Touch ID to view your copies.", symbol: "lock.fill", color: SpotTheme.timelineLock)
            DialogFoot {
                Button(action: unlock) { KeyLabel(title: "View Timeline", key: "↩") }
                    .buttonStyle(.dialogMain)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .dialogFrame(width: SpotTokens.timelineIntroWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SpotTheme.timelineStage)
    }
}
