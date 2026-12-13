import OpenspotCore
import SwiftUI

struct SettingsPlacePicture: View {
    let place: SpotPlace
    let spot: Spot
    let theme: ListedTheme?
    let wallpaper: CGImage?

    var body: some View {
        Color.clear
            .frame(minWidth: SpotTokens.pagePlaceMinWidth, idealWidth: SpotTokens.pagePlaceMinWidth, maxWidth: .infinity)
            .frame(height: SpotTokens.pagePlaceHeight)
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
        HStack(spacing: SpotTokens.pagePlaceSymbol) {
            SpotFieldPrompt.glyph
            Text(typed)
                .lineLimit(1)
            Spacer(minLength: 0)
            end()
        }
        .padding(.horizontal, SpotTokens.attachmentReach)
        .frame(width: SpotTokens.pagePlaceFieldWidth, height: SpotTokens.layout.fieldHeight)
        .background { SpotRoundShape(SurfaceEdge(card: .strip)).fill(SpotTheme.attachmentFace) }
    }

    private var field: some View {
        fieldStrip {
            SpotAttachmentCard(look: look)
        }
        .scaleEffect(SpotTokens.pagePlaceScale)
    }

    private var search: some View {
        VStack(spacing: SpotTokens.pagePlaceSymbol) {
            fieldStrip(typed: String(spot.name.prefix(SpotTokens.pagePlaceTyped))) { EmptyView() }
            HStack(spacing: SpotTokens.attachmentReach) {
                SettingsSpotIcon(spot: spot, side: SpotTokens.pagePlaceWindowIcon)
                Text(spot.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(height: SpotTokens.pagePlaceWindowIcon)
            .padding(SpotTokens.pagePlaceSymbol)
            .frame(width: SpotTokens.pagePlaceFieldWidth)
            .background { SpotRoundShape(radius: SpotTokens.pagePlaceRadius).fill(SpotTheme.attachmentFace) }
        }
        .scaleEffect(SpotTokens.pagePlaceScale)
    }
}
