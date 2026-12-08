import OpenspotCore
import SwiftUI

struct ManagePlaceRow: View {
    let model: SpotsModel
    let place: ManagePlace
    let count: Int
    let isPicked: Bool

    var body: some View {
        HStack(spacing: SpotTokens.settingsGroupGap) {
            Image(systemName: place.symbol)
                .font(SpotType.settingsCap)
                .foregroundStyle(SpotTheme.settingsTileInk)
                .frame(width: SpotTokens.managePlaceIcon, height: SpotTokens.managePlaceIcon)
                .background(tile, in: SpotRoundShape(radius: SpotTokens.managePlaceIcon * SpotTokens.settingsTileCorner))
            Text(place.title)
                .lineLimit(1)
            Spacer(minLength: 0)
            if count > 0 {
                if place.isAlert {
                    Text("\(count)")
                        .font(SpotType.settingsBadge)
                        .foregroundStyle(SpotTheme.settingsBadgeInk)
                        .frame(minWidth: SpotTokens.settingsBadge, minHeight: SpotTokens.settingsBadge)
                        .background(SpotTheme.settingsBadge, in: Circle())
                } else {
                    Text("\(count)")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.secondary))
                }
            }
        }
        .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.primary))
        .padding(SpotTokens.manageRowPadding)
        .background(isPicked ? SpotTheme.settingsSelection : .clear, in: SpotRoundShape(radius: SpotTokens.manageRowRadius))
        .contentShape(Rectangle())
        .onTapGesture { model.open(place: place) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(place.title)
    }

    private var tile: Color {
        switch place {
        case .needsYou: SpotTheme.settingsBadge
        case .installed: SpotTheme.settingsSelection
        case .updates, .store: SpotTheme.storeMine
        case .running: SpotTheme.settingsAccountTile
        }
    }
}
