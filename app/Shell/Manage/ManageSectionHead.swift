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
                Text(group.title)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let count = group.count {
                    Text("\(count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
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
