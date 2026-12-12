import OpenspotCore
import SwiftUI

struct LibraryFootButton: View {
    var symbol: String?
    var title: String?
    var isMenu = false

    var body: some View {
        HStack(spacing: SpotTokens.libraryRowPadding) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.title3)
            }
            if let title {
                Text(title)
                    .font(SpotType.settingsLine)
            }
            if isMenu {
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.horizontal, isMenu || title != nil ? SpotTokens.settingsAccountInset : 0)
        .frame(minWidth: SpotTokens.glyph, minHeight: SpotTokens.glyph)
        .spotGlass(.regular.interactive(), in: Capsule())
        .contentShape(Capsule())
    }
}
