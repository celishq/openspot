import OpenspotCore
import SwiftUI

struct SettingsSpotStage: View {
    let entry: SpotsModel.Entry
    let look: ListedTheme?
    let model: SpotsModel

    var body: some View {
        let sizes = model.sizes(of: entry)
        VStack(spacing: SpotTokens.settingsStageGap) {
            ForEach(Self.lines(of: sizes), id: \.self) { line in
                HStack(alignment: .top, spacing: SpotTokens.settingsStageGap) {
                    ForEach(line, id: \.self) { card($0, isPicked: $0 == entry.size, picks: sizes.count > 1) }
                }
            }
        }
        .padding(SpotTokens.settingsStageGap)
        .frame(maxWidth: .infinity)
        .background { SettingsThemeGround(look: look) }
        .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }

    private static func lines(of sizes: [SpotSize]) -> [[SpotSize]] {
        let narrow = sizes.filter { $0.columns <= 2 }
        let wide = sizes.filter { $0.columns > 2 }
        return [narrow, wide].filter { !$0.isEmpty }
    }

    private func card(_ size: SpotSize, isPicked: Bool, picks: Bool) -> some View {
        let scale = SpotTokens.settingsStageScale
        let frame = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        let ring = SpotRoundShape(radius: SurfaceEdge(card: size).radius * scale + SpotTokens.settingsLookRingGap)
        return VStack(spacing: SpotTokens.settingsLookWords) {
            SpotCardView(entry: entry, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                .environment(\.spotIsShown, true)
                .allowsHitTesting(false)
                .scaleEffect(scale)
                .frame(width: frame.width * scale, height: frame.height * scale)
                .padding(SpotTokens.settingsLookRingGap)
                .overlay {
                    if isPicked && picks { ring.strokeBorder(Color.accentColor, lineWidth: SpotTokens.settingsLookRing) }
                }
                .contentShape(Rectangle())
                .onTapGesture { model.setSize(size, of: entry.id) }
            if picks {
                Text("\(size.columns)×\(size.rows)")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(isPicked ? .primary : .secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(size.columns) by \(size.rows)")
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }
}
