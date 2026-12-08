import OpenspotCore
import SwiftUI

struct ManageSectionHead: View {
    let model: SpotsModel
    let group: ManageGroup

    var body: some View {
        Button { model.fold(group.id) } label: {
            HStack(spacing: SpotTokens.manageRowPadding) {
                Image(systemName: group.isFolded ? "chevron.right" : "chevron.down")
                    .foregroundStyle(.tertiary)
                    .frame(width: SpotTokens.manageListIcon)
                ManageSectionTitle(group: group, isLit: model.manage.litGroup == group.id)
                    .foregroundStyle(.secondary)
            }
            .font(SpotType.settingsCap)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, SpotTokens.manageHeadTop)
        .help(group.isFolded ? "Show \(group.title)" : "Hide \(group.title)")
        .accessibilityLabel(group.isFolded ? "Show \(group.title)" : "Hide \(group.title)")
    }
}
