import OpenspotCore
import SwiftUI

struct SpotButtonKey: View {
    let label: String
    var ink: SpotColor?

    var body: some View {
        legend
            .lineLimit(1)
            .padding(.horizontal, SpotTokens.buttonKeyPaddingX)
            .padding(.vertical, SpotTokens.buttonKeyPaddingY)
            .background(SpotTheme.ink.opacity(SpotTheme.fill), in: SpotRoundShape(radius: SpotTokens.buttonKeyCorner))
            .fixedSize()
    }

    @ViewBuilder
    private var legend: some View {
        let text = Text(label).font(SpotType.detail.weight(.medium).monospacedDigit())
        if let ink {
            text.foregroundStyle(ink.opacity(SpotTheme.secondary))
        } else {
            text.modifier(SpotSecondaryText())
        }
    }
}
