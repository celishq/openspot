import OpenspotCore
import SwiftUI

struct AlertDots: View {
    let model: SpotsModel

    var body: some View {
        let stack = model.alerts.stack
        HStack(spacing: 0) {
            ForEach(Array(stack.alerts.enumerated()), id: \.element.id) { place, alert in
                Button { model.showAlert(alert.id) } label: {
                    Circle()
                        .fill(SpotTheme.ink.opacity(place == stack.index ? 1 : SpotTheme.alertDotDim))
                        .frame(width: SpotTokens.alertDot, height: SpotTokens.alertDot)
                        .frame(width: SpotTokens.alertDots, height: SpotTokens.alertDots)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Alert \(place + 1) of \(stack.alerts.count)")
                .accessibilityAddTraits(place == stack.index ? .isSelected : [])
            }
        }
    }
}
