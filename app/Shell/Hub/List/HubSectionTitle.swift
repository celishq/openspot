import OpenspotCore
import SwiftUI

struct HubSectionTitle: View {
    let group: HubGroup
    let model: SpotsModel
    var folds = true

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            if folds {
                Button { model.fold(group.id) } label: {
                    HStack(spacing: SpotTokens.hubRowPadding) {
                        Image(systemName: group.isFolded ? "chevron.right" : "chevron.down")
                            .foregroundStyle(.tertiary)
                            .frame(width: SpotTokens.hubListIcon)
                        Text(group.title)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(group.isFolded ? "Show \(group.title)" : "Hide \(group.title)")
                .accessibilityLabel(group.isFolded ? "Show \(group.title)" : "Hide \(group.title)")
            } else {
                Text(group.title)
            }
            if let note = group.note {
                SettingsInfo(text: note)
            }
            if let count = group.count {
                Text("\(count)")
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
            if group.updatesAll {
                Button("Update All") { model.updateAll() }
                    .buttonStyle(.link)
                    .foregroundStyle(SpotTheme.accent)
                    .fixedSize()
            }
        }
    }
}
