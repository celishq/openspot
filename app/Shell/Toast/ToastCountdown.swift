import OpenspotCore
import SwiftUI

struct ToastCountdown: View {
    let toasts: Toasts?
    let lasts: TimeInterval
    let held: TimeInterval?
    let side: CGFloat
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        let endsAt = toasts?.endsAt
        TimelineView(.animation(paused: endsAt == nil || !isShown)) { context in
            let left = endsAt.map { min(max($0.timeIntervalSince(context.date), 0), lasts) } ?? held ?? lasts
            ZStack {
                SpotRing(fill: left / lasts, line: SpotTokens.toastRingLine, colour: SpotTheme.accent.color)
                Text("\(Int(left.rounded(.up)))")
                    .font(SpotType.toastCountdown)
                    .modifier(SpotInk())
            }
        }
        .frame(width: side, height: side)
    }
}
