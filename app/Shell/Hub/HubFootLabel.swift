import OpenspotCore
import SwiftUI

struct HubFootLabel: View {
    var symbol: String?
    var title: String?
    var isMenu = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.title3)
            }
            if let title {
                Text(title)
                    .font(SpotType.pageLine)
            }
            if isMenu {
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.horizontal, isMenu || title != nil ? SpotTokens.hubMargin : 0)
        .frame(minWidth: SpotTokens.glyph, minHeight: SpotTokens.glyph)
        .foregroundStyle(isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
        .spotGlass(.regular.interactive(isEnabled), in: Capsule())
        .contentShape(Capsule())
    }
}
