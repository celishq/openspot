import OpenspotCore
import SwiftUI

struct SpotButtonKey: View {
    let label: String

    var body: some View {
        Text(label)
            .font(SpotType.detail.weight(.medium).monospacedDigit())
            .modifier(SpotSecondaryText())
            .lineLimit(1)
            .padding(.horizontal, SpotTokens.buttonKeyPaddingX)
            .padding(.vertical, SpotTokens.buttonKeyPaddingY)
            .background(SpotTheme.ink.opacity(SpotTheme.fill), in: SpotRoundShape(radius: SpotTokens.buttonKeyCorner))
            .fixedSize()
    }
}
