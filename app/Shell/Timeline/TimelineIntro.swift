import OpenspotCore
import SwiftUI

struct TimelineIntro: View {
    let end: () -> Void

    var body: some View {
        DialogExplanation(symbol: "clock.arrow.circlepath", color: SpotTheme.timelineLock, title: "Timeline", line: "Openspot", heading: "Everything you copied, in one place", facts: TimelineReel.about, factColor: SpotTheme.accent.color, note: "Nothing leaves your Mac.", width: SpotTokens.timelineIntroWidth, doneTitle: "Continue", done: end)
    }
}
