import SwiftUI

/// How much is done, as the meters of the panel show it.
struct Meter: View {
    let done: Int
    let of: Int
    let ink: Color

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { place in
                Capsule().fill(ink.opacity(0.2)).overlay(alignment: .leading) {
                    Capsule().fill(ink).frame(width: of == 0 ? 0 : place.size.width * CGFloat(done) / CGFloat(of))
                }
            }
            .frame(height: 4)
            Text("\(done)/\(of)").font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundStyle(ink)
        }
        .allowsHitTesting(false)
    }
}
