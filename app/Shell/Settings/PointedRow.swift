import OpenspotCore
import SwiftUI

struct PointedRow: ViewModifier {
    let isPointed: () -> Bool
    let point: (Bool) -> Void

    func body(content: Content) -> some View {
        content
            .padding(SpotTokens.pageRowInset)
            .background { SpotTheme.ink.opacity(SpotTheme.hover).spotShown(isPointed()) }
            .padding(.vertical, SpotTokens.pageRowDivider)
            .contentShape(Rectangle())
            .onHover(perform: point)
            .padding(.vertical, -SpotTokens.pageRowDivider)
            .padding(-SpotTokens.pageRowInset)
    }
}
