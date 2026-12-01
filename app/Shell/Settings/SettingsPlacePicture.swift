import OpenspotCore
import SwiftUI

struct SettingsPlacePicture: View {
    let place: SpotPlace
    let spot: Spot
    let isOn: Bool

    var body: some View {
        ZStack {
            SpotTheme.highlight.opacity(SpotTheme.fill)
            switch place {
            case .search: search
            case .attachment: field
            case .menuBar: menuBar
            case .window: window
            case .float: float
            case .grid: EmptyView()
            }
        }
        .frame(width: SpotTokens.settingsPlaceWidth, height: SpotTokens.settingsPlaceHeight)
    }

    private var look: AttachmentChip.Look {
        spot.attachmentLook ?? .symbol(AttachmentChip.loadingSymbol)
    }

    private var shown: Double {
        isOn ? 1 : MotionTokens.hiddenOpacity
    }

    private var field: some View {
        HStack(spacing: 0) {
            SpotFieldPrompt.glyph
            Spacer(minLength: 0)
            SpotAttachmentCard(look: look)
                .opacity(shown)
        }
        .padding(.horizontal, SpotTokens.attachmentReach)
        .frame(width: SpotTokens.settingsPlaceFieldWidth, height: SpotTokens.layout.fieldHeight)
        .background { SpotRoundShape(SurfaceEdge(card: .strip)).fill(SpotTheme.attachmentFace) }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var search: some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            HStack(spacing: 0) {
                SpotFieldPrompt.glyph
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SpotTokens.attachmentReach)
            .frame(width: SpotTokens.settingsPlaceFieldWidth, height: SpotTokens.layout.fieldHeight)
            .background { SpotRoundShape(SurfaceEdge(card: .strip)).fill(SpotTheme.attachmentFace) }
            HStack(spacing: SpotTokens.attachmentReach) {
                SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                Text(spot.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(SpotTokens.settingsPlaceSymbol)
            .frame(width: SpotTokens.settingsPlaceFieldWidth)
            .background { SpotRoundShape(radius: SpotTokens.settingsPlaceRadius).fill(SpotTheme.attachmentFace) }
            .opacity(shown)
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var menuBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: SpotTokens.settingsPlaceSymbol) {
                Spacer(minLength: 0)
                symbol(spot.symbol)
                    .opacity(shown)
                ForEach(Self.menuBarItems, id: \.self) { symbol($0).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, SpotTokens.settingsPlaceSymbol)
            .frame(height: SpotTokens.settingsPlaceBar)
            .background(SpotTheme.attachmentFace)
            Spacer(minLength: 0)
        }
    }

    private var window: some View {
        VStack(spacing: 0) {
            SpotTheme.highlight.opacity(SpotTheme.fill)
                .frame(height: SpotTokens.settingsPlaceBar)
            SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                .opacity(shown)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: SpotTokens.settingsPlaceWindowWidth, height: SpotTokens.settingsPlaceWindowHeight)
        .background(SpotTheme.attachmentFace)
        .clipShape(SpotRoundShape(radius: SpotTokens.settingsPlaceWindowRadius))
    }

    private var float: some View {
        ZStack(alignment: .bottomTrailing) {
            SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                .opacity(shown)
                .frame(width: SpotTokens.settingsPlaceFloatWidth, height: SpotTokens.settingsPlaceFloatHeight)
                .background(SpotTheme.attachmentFace)
                .clipShape(SpotRoundShape(radius: SpotTokens.settingsPlaceWindowRadius))
            Image(systemName: "cursorarrow")
                .resizable()
                .scaledToFit()
                .frame(width: SpotTokens.settingsPlacePointer, height: SpotTokens.settingsPlacePointer)
                .offset(x: SpotTokens.settingsPlacePointer, y: SpotTokens.settingsPlacePointer)
        }
    }

    private static let menuBarItems = ["wifi", "battery.75percent"]

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            .frame(width: SpotTokens.settingsPlaceSymbol, height: SpotTokens.settingsPlaceSymbol)
    }
}
