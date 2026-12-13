import OpenspotCore
import SwiftUI

struct ToastCountdown: View {
    let toasts: Toasts?
    let lasts: TimeInterval
    let side: CGFloat
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        let countdown = toasts?.countdown
        TimelineView(.animation(paused: countdown?.isRunning != true || !isShown)) { context in
            let left = min(countdown?.left(at: context.date) ?? lasts, lasts)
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
