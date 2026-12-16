import OpenspotCore
import SwiftUI

struct SettingsKeyFace: View {
    let label: String
    let look: KeyUse.Look
    let owner: SettingRow?
    let isOn: Bool
    let isHalf: Bool
    let spot: Spot?
    let unit: CGFloat
    let ring: SettingsKeyRing

    var body: some View {
        content
            .foregroundStyle(isColored ? AnyShapeStyle(SpotTheme.settingsKeyInk) : AnyShapeStyle(.primary))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: SpotRoundShape(radius: SpotTokens.pageKeyRadius))
            .overlay { ring }
    }

    @ViewBuilder
    private var content: some View {
        if let owner {
            let icon = SettingsKeyIcon(row: owner, spot: spot, side: SpotTokens.pageKeyIcon(unit: unit, isHalf: isHalf))
            if isHalf {
                HStack(spacing: unit * SpotTokens.pageHalfKeyGapShare) {
                    icon
                    Text(label).font(SpotType.pageLine)
                }
            } else {
                VStack(spacing: 0) {
                    icon
                    Text(label).font(SpotType.pageOwnedKey(unit: unit))
                }
            }
        } else {
            Text(label).font(SpotType.pageLine)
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
