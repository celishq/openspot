import OpenspotCore
import SwiftUI

struct LookPlacement: View {
    let chosen: Skin.Lay
    let pick: (Skin.Lay) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: SpotTokens.pageSheetGap) {
            ForEach([Skin.Lay.panel, .cards, .pieces], id: \.self) { lay in
                choice(lay)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func choice(_ lay: Skin.Lay) -> some View {
        let isChosen = lay == chosen
        let shape = SpotRoundShape(radius: SpotTokens.pageLookBlockCorner)
        return VStack(spacing: SpotTokens.pageLookWords) {
            LookPlacementGlyph(lay: lay)
            Text(lay.title)
                .font(SpotType.pageLine)
                .fontWeight(isChosen ? .semibold : .regular)
                .lineLimit(1)
        }
        .padding(SpotTokens.pageLookBlockRow)
        .frame(maxWidth: .infinity)
        .background(isChosen ? Color.accentColor.opacity(SpotTheme.settingsChosenFill) : SpotTheme.settingsToolCard, in: shape)
        .overlay(shape.strokeBorder(isChosen ? Color.accentColor : Color.primary.opacity(SpotTheme.settingsRim), lineWidth: isChosen ? SpotTokens.pageLookRing : SpotTokens.pageRim))
        .frame(width: SpotTokens.pageLookPlacementWidth)
        .contentShape(Rectangle())
        .onTapGesture { pick(lay) }
        .help(lay.line)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lay.title)
        .accessibilityHint(lay.line)
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default) { pick(lay) }
    }
}

extension Skin.Lay {
    var title: String {
        switch self {
        case .panel: "Whole Panel"
        case .cards: "Each Card"
        case .pieces: "Tiled"
        }
    }

    var line: String {
        switch self {
        case .panel: "One picture across all cards"
        case .cards: "The whole picture in each card"
        case .pieces: "A different part in each card"
        }
    }
}
