import OpenspotCore
import SwiftUI

struct StoreKindRow: View {
    let kind: StoreAddKind
    let choose: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: SpotTokens.settingsValueGap) {
            kind.mark
                .frame(width: SpotTokens.storeMarkerWidth)
            VStack(alignment: .leading) {
                Text(kind.title)
                Text(kind.detail)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding(SpotTokens.settingsInfoPadding)
        .background(SpotTheme.ink.opacity(isHovered ? SpotTheme.fill : SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.settingsCorner))
        .contentShape(SpotRoundShape(radius: SpotTokens.settingsCorner))
        .onTapGesture(perform: choose)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(.isButton)
    }
}
