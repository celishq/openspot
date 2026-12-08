import OpenspotCore
import SwiftUI

struct ManageRow: View {
    let model: SpotsModel
    let item: ManageItem
    let place: ManagePlace
    let isPicked: Bool

    var body: some View {
        HStack(spacing: SpotTokens.settingsGroupGap) {
            icon
            VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                Text(item.title)
                    .font(SpotType.strong)
                    .lineLimit(1)
                Text(line)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            marks
        }
        .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.primary))
        .padding(SpotTokens.manageRowPadding)
        .background(isPicked ? SpotTheme.settingsSelection : .clear, in: SpotRoundShape(radius: SpotTokens.manageRowRadius))
        .contentShape(Rectangle())
        .onTapGesture { model.pick(item.id) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
    }

    private var line: String {
        guard let author = item.author else { return item.line }
        return item.line.isEmpty ? author : "\(item.line) · \(author)"
    }

    @ViewBuilder
    private var icon: some View {
        switch item.kind {
        case .page(let section):
            SettingsTile(symbol: section.symbol, color: SpotTheme.settings(section), side: SpotTokens.manageIcon)
        case .spot(let spot), .store(let spot):
            SettingsSpotIcon(spot: spot, side: SpotTokens.manageIcon)
        case .row(let row):
            SettingsTile(symbol: row.icon, color: row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(row.spot, symbol: nil), side: SpotTokens.manageIcon)
        }
    }

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .page, .row:
            EmptyView()
        case .store:
            pill(item.isInstalled ? "Installed" : "Get")
        case .spot:
            if place == .updates {
                pill("Update")
            } else {
                if item.needsYou {
                    Text("!")
                        .font(SpotType.settingsBadge)
                        .foregroundStyle(SpotTheme.settingsBadgeInk)
                        .frame(width: SpotTokens.settingsBadge, height: SpotTokens.settingsBadge)
                        .background(SpotTheme.settingsBadge, in: Circle())
                }
                if item.isRunning {
                    Circle()
                        .fill(SpotTheme.settingsDone)
                        .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                }
                if item.isOffPanel {
                    Text("Off panel")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.secondary))
                }
            }
        }
    }

    private func pill(_ words: String) -> some View {
        Text(words)
            .font(SpotType.settingsCap)
            .padding(.horizontal, SpotTokens.manageRowPadding)
            .padding(.vertical, SpotTokens.manageRowGap)
            .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
    }
}
