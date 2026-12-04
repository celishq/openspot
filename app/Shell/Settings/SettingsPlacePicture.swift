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
            case .searchItems: items
            case .attachment: field
            case .menu: menu
            case .menuBar: menuBar
            case .window: window
            case .float: float
            case .grid: EmptyView()
            }
        }
        .frame(minWidth: SpotTokens.settingsPlaceMinWidth, idealWidth: SpotTokens.settingsPlaceMinWidth, maxWidth: SpotTokens.settingsPlaceWidth)
        .frame(height: SpotTokens.settingsPlaceHeight)
    }

    private var look: AttachmentChip.Look {
        spot.attachmentLook ?? .symbol(AttachmentChip.loadingSymbol)
    }

    private var shown: Double {
        isOn ? 1 : MotionTokens.hiddenOpacity
    }

    private func fieldStrip(@ViewBuilder _ end: () -> some View) -> some View {
        HStack(spacing: 0) {
            SpotFieldPrompt.glyph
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
                .opacity(shown)
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var search: some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            fieldStrip { EmptyView() }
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

    private var items: some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            fieldStrip { EmptyView() }
            HStack(spacing: SpotTokens.settingsPlaceSymbol) {
                menuLine
                menuLine
                menuLine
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

    private var menu: some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            menuLine
            menuLine
            HStack(spacing: SpotTokens.attachmentReach) {
                SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                Text(spot.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .opacity(shown)
        }
        .padding(SpotTokens.settingsPlaceSymbol)
        .frame(width: SpotTokens.settingsPlaceFieldWidth)
        .background { SpotRoundShape(radius: SpotTokens.settingsPlaceRadius).fill(SpotTheme.attachmentFace) }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var menuLine: some View {
        SpotTheme.highlight.opacity(SpotTheme.fill)
            .frame(height: SpotTokens.settingsPlaceWindowIcon)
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
