import OpenspotCore
import SwiftUI

struct SpotColorBar: ViewModifier {
    let color: PartColor?

    func body(content: Content) -> some View {
        if let color {
            HStack(spacing: SpotTokens.colorBarGap) {
                RoundedRectangle(cornerRadius: SpotTokens.colorBarWidth / 2, style: .continuous)
                    .fill(color.colour)
                    .frame(width: SpotTokens.colorBarWidth)
                content
            }
        } else {
            content
        }
    }
}
