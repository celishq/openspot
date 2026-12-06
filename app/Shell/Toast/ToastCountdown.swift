import OpenspotCore
import SwiftUI

struct ToastCountdown: View {
    let toasts: Toasts?
    let side: CGFloat
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        let endsAt = toasts?.endsAt
        TimelineView(.animation(paused: endsAt == nil || !isShown)) { context in
            SpotRing(fill: endsAt.map { min(max($0.timeIntervalSince(context.date) / (toasts?.front?.lasts ?? Toasts.duration), 0), 1) } ?? 1, line: SpotTokens.lineRingLine)
        }
        .frame(width: side, height: side)
    }
}
