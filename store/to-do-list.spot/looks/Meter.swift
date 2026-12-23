import SwiftUI

/// How much is done, as the meters of the panel show it. It moves both ways, also when a tick leaves at once.
struct Meter: View {
    let done: Int
    let of: Int
    let ink: Color

    var body: some View {
        HStack(spacing: 12) {
            GeometryReader { place in
                Capsule().fill(ink.opacity(0.2)).overlay(alignment: .leading) {
                    Capsule().fill(ink).frame(width: of == 0 ? 0 : place.size.width * CGFloat(done) / CGFloat(of))
                }
            }
            .frame(height: 4)
            .animation(.smooth(duration: 0.3), value: [done, of])
            Text("\(done)/\(of)").font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(ink)
        }
        .allowsHitTesting(false)
    }
}
