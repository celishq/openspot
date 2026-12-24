import SwiftUI

struct SpotFieldArea: View {
    let rect: CGRect
    let isOn: Bool
    let onHover: (HoverPhase) -> Void

    var body: some View {
        Color.clear
            .frame(width: rect.width, height: rect.height)
            .transaction { $0.animation = nil }
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .spotWindow, perform: onHover)
            .offset(x: rect.minX, y: rect.minY)
            .allowsHitTesting(isOn)
    }
}
