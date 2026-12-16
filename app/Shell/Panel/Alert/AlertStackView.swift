import OpenspotCore
import SwiftUI

struct AlertStackView: View {
    let model: SpotsModel
    @State private var isHovered = false

    var body: some View {
        let stack = model.alerts.stack
        let size = model.alertPlace.size
        let edge = SurfaceEdge(card: size)
        let shape = SpotRoundShape(edge)
        let width = SpotTokens.width(columns: size.columns)
        ZStack(alignment: .topLeading) {
            ForEach(Array(stack.alerts.enumerated()), id: \.element.id) { place, alert in
                let isCurrent = place == stack.index
                AlertFaceView(model: model, alert: alert, isCurrent: isCurrent)
                    .offset(x: CGFloat(place - stack.index) * width)
                    .allowsHitTesting(isCurrent)
                    .accessibilityHidden(!isCurrent)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: SpotTokens.height(rows: size.rows), alignment: .topLeading)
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
