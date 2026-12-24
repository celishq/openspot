import OpenspotCore
import SwiftUI

struct SpotTimeLeft: View {
    let left: TimeLeft
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place

    var body: some View {
        if !moves {
            Text(left.end, style: .time).lineLimit(1)
        } else if place.plays(isShown: isShown, moves: moves) {
            TimelineView(SpotTimeLeftSchedule(left: left)) { words(at: $0.date) }
        } else {
            words(at: .now)
        }
    }

    private func words(at time: Date) -> some View {
        let text = Text(verbatim: left.text(at: time)).monospacedDigit()
        return (left.isEnding(at: time) ? text.foregroundStyle(SpotTheme.warn) : text).lineLimit(1)
    }
}
