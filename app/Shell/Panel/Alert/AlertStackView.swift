import OpenspotCore
import SwiftUI

struct AlertStackView: View {
    let model: SpotsModel
    @State private var isHovered = false

    var body: some View {
        let stack = model.alerts.stack
        let place = model.alertPlace
        let edge = SurfaceEdge(card: place.size)
        let shape = SpotRoundShape(edge)
        let width = place.rect.width
        ZStack(alignment: .topLeading) {
            ForEach(Array(stack.alerts.enumerated()), id: \.element.id) { index, alert in
                let isCurrent = index == stack.index
                AlertFaceView(model: model, alert: alert, isCurrent: isCurrent)
                    .offset(x: CGFloat(index - stack.index) * width)
                    .allowsHitTesting(isCurrent)
                    .accessibilityHidden(!isCurrent)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: place.rect.height, alignment: .topLeading)
        .clipShape(shape)
        .environment(\.spotSurfaceEdge, edge)
        .modifier(AlertRing(model: model, shape: shape))
        .modifier(SpotGlass(shape: shape))
        .contentShape(shape)
        .onTapGesture { model.openAlert() }
        .overlay(alignment: .topLeading) {
            if let shown = stack.shown {
                SpotCornerButton(symbol: "xmark", label: shown.waits ? "Close without an answer" : "Dismiss", corner: .leading, edge: edge) { model.closeAlert(shown.id) }
                    .spotShown(isHovered)
                    .animation(SpotMotion.fade(isShown: isHovered), value: isHovered)
                    .allowsHitTesting(isHovered)
            }
        }
        .overlay(alignment: .bottom) {
            if stack.alerts.count > 1 {
                AlertDots(model: model)
                    .offset(y: SpotTokens.alertDots + SpotTokens.alertDotsGap)
                    .transition(.opacity)
            }
        }
        .onHover { isHovered = $0 }
        .modifier(SpotPointerMove { model.point(at: .alerts) })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Alerts")
    }
}

private struct AlertRing: ViewModifier {
    let model: SpotsModel
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        content.modifier(SpotSelectionRing(isSelected: model.isOnAlerts && model.openSheetID == nil, shape: shape))
    }
}
