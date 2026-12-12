import OpenspotCore
import SwiftUI

struct LibraryFootButton: View {
    let symbol: String
    var isMenu = false

    var body: some View {
        HStack(spacing: SpotTokens.libraryRowPadding) {
            Image(systemName: symbol)
                .font(.title3)
            if isMenu {
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.horizontal, isMenu ? SpotTokens.settingsAccountInset : 0)
        .frame(minWidth: SpotTokens.glyph, minHeight: SpotTokens.glyph)
        .spotGlass(.regular.interactive(), in: Capsule())
        .contentShape(Capsule())
    }
}
