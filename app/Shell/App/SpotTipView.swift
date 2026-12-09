import OpenspotCore
import SwiftUI

struct SpotTipView: View {
    static let delay: Duration = .milliseconds(500)

    let model: SpotsModel
    let windowOrigin: CGPoint
    var scale: CGFloat = 1
    @State private var isShown = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let tip = model.tip, case .below(let mark) = tip.anchor {
                SpotTipPill(text: tip.text, wraps: true)
                    .frame(width: windowOrigin.x + mark.maxX, alignment: .trailing)
                    .offset(y: windowOrigin.y + mark.maxY + SpotTokens.tipGap)
                    .spotShown(isShown)
            } else if let tip = model.tip, model.isArranging, model.carried == nil, model.resize == nil, let top = top(of: tip) {
                SpotTipPill(text: tip.text)
                    .position(x: windowOrigin.x + top.x * scale, y: windowOrigin.y + top.y * scale + SpotTokens.tipGap + SpotTokens.hintPillHeight / 2)
                    .spotShown(isShown)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .task(id: model.tip) {
            isShown = false
            guard model.tip != nil else { return }
            try? await Task.sleep(for: Self.delay)
            if !Task.isCancelled { withAnimation(SpotMotion.fade(isShown: true)) { isShown = true } }
        }
    }

    private func top(of tip: SpotTip) -> CGPoint? {
        guard let index = model.visible.firstIndex(where: { $0.id == tip.id }),
              let placement = model.placements.first(where: { $0.index == index }) else { return nil }
        let rect = placement.rect
        let inset = SurfaceEdge(card: placement.size).rim
        let origin = SpotTokens.panelOrigin()
        let x = tip.anchor == .trailingCorner ? rect.maxX - inset : rect.minX + inset
        return CGPoint(x: origin.x + x, y: origin.y + rect.minY + inset + SpotTokens.cornerMark / 2)
    }
}
