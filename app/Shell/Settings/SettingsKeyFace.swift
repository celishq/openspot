import OpenspotCore
import SwiftUI

struct SettingsKeyFace: View {
    let label: String
    let state: KeyState
    let isOn: Bool
    let hasDot: Bool
    let spot: Spot?
    let unit: CGFloat

    var body: some View {
        Text(label)
            .font(SpotType.pageLine)
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: SpotRoundShape(radius: SpotTokens.pageKeyRadius))
            .overlay(alignment: .topTrailing) {
                if let owner = state.owner {
                    let side = SpotTokens.pageKeyIcon(unit: unit)
                    SettingsKeyIcon(row: owner, spot: spot, side: side)
                        .offset(x: side / 2, y: -side / 2)
                } else if hasDot {
                    let side = SpotTokens.pageKeyDot(unit: unit)
                    Circle()
                        .fill(ink)
                        .frame(width: side, height: side)
                        .padding(side)
                }
            }
    }

    private var fill: Color {
        if isOn { return .accentColor }
        return switch state {
        case .free: Color.primary.opacity(SpotTheme.settingsQuietFill)
        case .used: Color.primary.opacity(SpotTheme.settingsUsedFill)
        case .clash: SpotTheme.settingsClash
        case .closed: .clear
        }
    }

    private var ink: AnyShapeStyle {
        if isOn { return AnyShapeStyle(SpotTheme.settingsKeyInk) }
        return switch state {
        case .free: AnyShapeStyle(.secondary)
        case .used: AnyShapeStyle(.primary)
        case .clash: AnyShapeStyle(SpotTheme.settingsKeyInk)
        case .closed: AnyShapeStyle(.tertiary)
        }
    }
}
