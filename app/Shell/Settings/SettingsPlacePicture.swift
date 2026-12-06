import OpenspotCore
import SwiftUI

struct SettingsPlacePicture: View {
    let place: SpotPlace
    let spot: Spot
    let isOn: Bool
    let theme: ListedTheme?
    let wallpaper: CGImage?

    var body: some View {
        Color.clear
            .frame(minWidth: SpotTokens.settingsPlaceMinWidth, idealWidth: SpotTokens.settingsPlaceMinWidth, maxWidth: .infinity)
            .aspectRatio(SpotTokens.settingsPlaceAspect, contentMode: .fit)
            .frame(minHeight: SpotTokens.settingsPlaceHeight, maxHeight: SpotTokens.settingsPlaceMaxHeight)
            .frame(maxWidth: .infinity)
            .overlay { picture }
            .background { SettingsThemeGround(look: theme, wallpaper: wallpaper) }
    }

    private var picture: some View {
        ZStack {
            switch place {
            case .search: search
            case .searchItems: items
            case .attachment: field
            case .menu: menu
            case .menuBar: menuBar
            case .window: window
            case .float: float
            case .panel: EmptyView()
            }
        }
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
                .modifier(SettingsPlaced(isOn: isOn))
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var search: some View {
        searchResults(typed: String(spot.name.prefix(SpotTokens.settingsPlaceTyped))) {
            HStack(spacing: SpotTokens.attachmentReach) {
                SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                Text(spot.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(height: SpotTokens.settingsPlaceWindowIcon)
        }
    }

    private var items: some View {
        searchResults(typed: SpotTokens.settingsPlaceQuery) {
            ForEach(0..<SpotTokens.settingsPlaceItems, id: \.self) { _ in
                HStack(spacing: SpotTokens.attachmentReach) {
                    SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                    menuLine
                    Text(spot.name)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(height: SpotTokens.settingsPlaceWindowIcon)
            }
        }
    }

    private func searchResults(typed: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            fieldStrip(typed: typed) { EmptyView() }
            VStack(spacing: SpotTokens.settingsPlaceSymbol) {
                rows()
            }
            .padding(SpotTokens.settingsPlaceSymbol)
            .frame(width: SpotTokens.settingsPlaceFieldWidth)
            .background { SpotRoundShape(radius: SpotTokens.settingsPlaceRadius).fill(SpotTheme.attachmentFace) }
            .modifier(SettingsPlaced(isOn: isOn))
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var menuBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: SpotTokens.settingsPlaceSymbol) {
                Spacer(minLength: 0)
                symbol(spot.symbol)
                    .modifier(SettingsPlaced(isOn: isOn))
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
                .modifier(SettingsPlaced(isOn: isOn))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: SpotTokens.settingsPlaceWindowWidth, height: SpotTokens.settingsPlaceWindowHeight)
        .background(SpotTheme.attachmentFace)
        .clipShape(SpotRoundShape(radius: SpotTokens.settingsPlaceWindowRadius))
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsPlaceSymbol) {
            HStack(spacing: SpotTokens.attachmentReach) {
                Image(systemName: Thing.ContentType.link.symbol)
                Text(Thing.ContentType.link.example)
                    .lineLimit(1)
            }
            .padding(.horizontal, SpotTokens.settingsPlaceSymbol)
            .frame(height: SpotTokens.settingsPlaceWindowIcon + SpotTokens.settingsPlaceSymbol)
            .background { Capsule().fill(SpotTheme.attachmentFace) }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "cursorarrow")
                    .offset(x: SpotTokens.settingsPlacePointer, y: SpotTokens.settingsPlacePointer)
            }
            actionsMenu
        }
        .scaleEffect(SpotTokens.settingsPlaceScale)
    }

    private var actionsMenu: some View {
        VStack(spacing: SpotTokens.settingsPlaceSymbol) {
            menuLine
            menuLine
            HStack(spacing: SpotTokens.attachmentReach) {
                SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                Text(spot.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .modifier(SettingsPlaced(isOn: isOn))
        }
        .padding(SpotTokens.settingsPlaceSymbol)
        .frame(width: SpotTokens.settingsPlaceFieldWidth)
        .background { SpotRoundShape(radius: SpotTokens.settingsPlaceRadius).fill(SpotTheme.attachmentFace) }
    }

    private var menuLine: some View {
        SpotTheme.highlight.opacity(SpotTheme.fill)
            .frame(height: SpotTokens.settingsPlaceWindowIcon)
            .clipShape(SpotRoundShape(radius: SpotTokens.settingsPlaceWindowRadius))
    }

    private var float: some View {
        ZStack(alignment: .bottomTrailing) {
            SettingsSpotIcon(spot: spot, side: SpotTokens.settingsPlaceWindowIcon)
                .modifier(SettingsPlaced(isOn: isOn))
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

private struct SettingsPlaced: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content
            .grayscale(isOn ? 0 : 1)
            .opacity(isOn ? 1 : SpotTheme.settingsPlaceOff)
            .scaleEffect(isOn ? 1 : SpotTokens.settingsPlaceOffScale)
            .animation(SpotMotion.move, value: isOn)
    }
}
