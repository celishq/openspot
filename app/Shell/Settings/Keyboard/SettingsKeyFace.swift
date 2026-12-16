import OpenspotCore
import SwiftUI

struct SettingsKeyFace: View {
    let label: String
    let look: KeyUse.Look
    let owner: SettingRow?
    let isOn: Bool
    let spot: Spot?
    let unit: CGFloat
    let ring: SettingsKeyRing

    var body: some View {
        Text(label)
            .font(SpotType.pageLine)
            .foregroundStyle(isColored ? AnyShapeStyle(SpotTheme.settingsKeyInk) : AnyShapeStyle(.primary))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: SpotRoundShape(radius: SpotTokens.pageKeyRadius))
            .opacity(look == .closed && !isOn ? SpotTheme.settingsClosedKey : 1)
            .overlay { ring }
            .overlay(alignment: .topTrailing) {
                if let owner {
                    let side = SpotTokens.pageKeyIcon(unit: unit)
                    SettingsKeyIcon(row: owner, spot: spot, side: side)
                        .offset(x: side / 2, y: -side / 2)
                }
            }
    }

    private var isColored: Bool {
        isOn || look == .clash
    }

    private var fill: Color {
        if isOn { return .accentColor }
        return look == .clash ? SpotTheme.settingsClash : Color.primary.opacity(SpotTheme.settingsQuietFill)
    }
}
