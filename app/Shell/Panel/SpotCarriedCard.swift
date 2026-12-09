import OpenspotCore
import SwiftUI

struct SpotCarriedCard: View {
    let model: SpotsModel
    let windowOrigin: CGPoint

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let carry = model.carry {
                card(of: carry)
                    .transformEnvironment(\.spotDrawsGlass) { if !carry.isOverPanel { $0 = false } }
                    .modifier(SpotLiftedCard(isLifted: model.landing != carry.entry.id, isSolid: true, size: carry.size))
                    .scaleEffect(carry.scale, anchor: UnitPoint(x: carry.grab.x, y: carry.grab.y))
                .transition(.asymmetric(insertion: .scale(scale: 1 / MotionTokens.liftedScale), removal: .opacity))
            }
        }
        .modifier(CarriedPlace(lift: model.lift, windowOrigin: windowOrigin))
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func card(of carry: SpotCarry) -> some View {
        if let face = carry.face {
            StoreCardPreview(spot: carry.entry.spot, face: face, size: carry.size, scale: 1)
        } else {
            SpotCardView(
                entry: carry.entry,
                size: carry.size,
                index: -1,
                isPressed: false,
                takesDrag: false,
                isDropTarget: false,
                model: model,
                onTap: {}
            )
        }
    }
}

private struct CarriedPlace: ViewModifier {
    let lift: SpotLift
    let windowOrigin: CGPoint

    func body(content: Content) -> some View {
        content.offset(x: windowOrigin.x + lift.origin.x, y: windowOrigin.y + lift.origin.y)
    }
}
