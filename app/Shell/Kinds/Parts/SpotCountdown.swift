import OpenspotCore
import SwiftUI

struct SpotCountdown: View {
    let countdown: Countdown
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place

    var body: some View {
        if !moves, case .running(let end) = countdown {
            Text(end, style: .time).lineLimit(1)
        } else if place.plays(isShown: isShown, moves: moves) {
            TimelineView(SpotCountdownSchedule(countdown: countdown)) { words(at: $0.date) }
        } else {
            words(at: .now)
        }
    }

    private func words(at time: Date) -> some View {
        let text = Text(verbatim: countdown.text(at: time)).monospacedDigit()
        return (countdown.isEnding(at: time) ? text.foregroundStyle(SpotTheme.warn) : text).lineLimit(1)
    }
}
