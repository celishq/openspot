import OpenspotCore
import SwiftUI

struct SpotSkinSurface: View {
    let coat: SpotWornSkin
    let edge: any SpotSkinEdge
    @Environment(\.spotSkinRole) private var role
    @Environment(\.spotSkinSeed) private var seed
    @Environment(\.spotSkinHand) private var hand

    var body: some View {
        if coat.picture == nil {
            Color.clear
        } else if coat.skin.flow > 0 {
            SpotSkinFlow(skin: coat.skin) { surface($0) }
        } else {
            surface(0)
        }
    }

    @ViewBuilder
    private func surface(_ flow: Double) -> some View {
        if let hand, coat.skin.material != .flat {
            SpotSkinMotion(hand: hand, skin: coat.skin) { look($0.flowing(flow)) }
        } else {
            look(SpotSkinPose().flowing(flow))
        }
    }

    @ViewBuilder
    private func look(_ pose: SpotSkinPose) -> some View {
        if let picture = coat.picture, let rect = edge.skinRect {
            SpotSkinPatch(coat: coat, picture: picture, rect: rect, radius: edge.skinRadius(in: rect.size), role: role, seed: seed, flow: pose.flow)
        } else if let picture = coat.picture {
            SpotSkinFill(coat: coat, picture: picture, edge: edge, role: role, seed: seed, pose: pose)
        }
    }
}

private struct SpotSkinFill: View {
    let coat: SpotWornSkin
    let picture: SpotSkinPicture
    let edge: any SpotSkinEdge
    let role: SpotSkinRole
    let seed: CGPoint
    let pose: SpotSkinPose
    @Environment(\.spotSkinPanel) private var panel

    var body: some View {
        let coat = coat, picture = picture, edge = edge, role = role, seed = seed, pose = pose
        let bleed = coat.bleed, panel = panel ?? SpotSkinPanel.size, corner = SpotSkinPanel.corner
        SpotTheme.maskInk
            .visualEffect { content, proxy in
                let size = CGSize(width: proxy.size.width - 2 * bleed, height: proxy.size.height - 2 * bleed)
                let place = proxy.frame(in: .named(SpotsView.windowSpace))
                let frame = CGRect(x: place.midX - size.width / 2 - corner, y: place.midY - size.height / 2 - corner, width: size.width, height: size.height)
                return content.colorEffect(coat.shader(of: frame, inset: CGPoint(x: bleed, y: bleed), radius: edge.skinRadius(in: size), in: panel, role: role, seed: seed, pose: pose, picture: picture))
            }
            .padding(-bleed)
            .allowsHitTesting(false)
    }
}

private struct SpotSkinPatch: View, @preconcurrency Animatable {
    let coat: SpotWornSkin
    let picture: SpotSkinPicture
    var rect: CGRect
    var radius: CGFloat
    let role: SpotSkinRole
    let seed: CGPoint
    let flow: Double
    @Environment(\.spotSkinPanel) private var panel

    var animatableData: AnimatablePair<CGRect.AnimatableData, CGFloat> {
        get { AnimatablePair(rect.animatableData, radius) }
        set {
            rect.animatableData = newValue.first
            radius = newValue.second
        }
    }

    var body: some View {
        let bleed = coat.bleed, corner = SpotSkinPanel.corner
        SpotTheme.maskInk
            .colorEffect(coat.shader(
                of: rect.offsetBy(dx: -corner, dy: -corner), inset: CGPoint(x: rect.minX + bleed, y: rect.minY + bleed), radius: radius,
                in: panel ?? SpotSkinPanel.size, role: role, seed: seed, pose: SpotSkinPose().flowing(flow), picture: picture
            ))
            .padding(-bleed)
            .allowsHitTesting(false)
    }
}
