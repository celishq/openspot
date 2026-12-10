import OpenspotCore
import SwiftUI

struct SettingsPlacePicture: View {
    let place: SpotPlace
    let spot: Spot
    let theme: ListedTheme?
    let wallpaper: CGImage?

    var body: some View {
        Color.clear
            .frame(minWidth: SpotTokens.settingsPlaceMinWidth, idealWidth: SpotTokens.settingsPlaceMinWidth, maxWidth: .infinity)
            .frame(height: SpotTokens.settingsPlaceHeight)
            .overlay { picture }
            .clipped()
            .background { SettingsThemeGround(look: theme, wallpaper: wallpaper) }
    }

    @ViewBuilder
    private var picture: some View {
        if place == .attachment { field } else { search }
    }

    private var look: AttachmentChip.Look {
        spot.attachmentLook ?? .symbol(AttachmentChip.loadingSymbol)
    }

    private func fieldStrip(typed: String = "", @ViewBuilder _ end: () -> some View) -> some View {
        HStack(spacing: SpotTokens.settingsPlaceSymbol) {
            SpotFieldPrompt.glyph
            Text(typed)
                .lineLimit(1)
            Spacer(minLength: 0)
            end()
        }
        .padding(.horizontal, SpotTokens.attachmentReach)
        .frame(width: SpotTokens.settingsPlaceFieldWidth, height: SpotTokens.layout.fieldHeight)
        .background { SpotRoundShape(SurfaceEdge(card: .strip)).fill(SpotTheme.attachmentFace) }
    }

    private var field: some View {
        fieldStrip {
            SpotAttachmentCard(look: look)
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var search: some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            fieldStrip(typed: String(spot.name.prefix(SpotTokens.settingsPlaceTyped))) { EmptyView() }
            HStack(spacing: SpotTokens.attachmentReach) {
                SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                Text(spot.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(height: SpotTokens.settingsPlaceWindowIcon)
            .padding(SpotTokens.settingsPlaceSymbol)
            .frame(width: SpotTokens.settingsPlaceFieldWidth)
            .background { SpotRoundShape(radius: SpotTokens.settingsPlaceRadius).fill(SpotTheme.attachmentFace) }
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }
}
