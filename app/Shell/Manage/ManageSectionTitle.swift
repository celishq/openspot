import OpenspotCore
import SwiftUI

struct ManageSectionTitle: View {
    let group: ManageGroup
    var model: SpotsModel?

    var body: some View {
        HStack(spacing: SpotTokens.manageRowPadding) {
            if let model {
                Button { model.fold(group.id) } label: {
                    HStack(spacing: SpotTokens.manageRowPadding) {
                        Image(systemName: group.isFolded ? "chevron.right" : "chevron.down")
                            .foregroundStyle(.tertiary)
                            .frame(width: SpotTokens.manageListIcon)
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
            Spacer(minLength: 0)
            if let count = group.count {
                Text("\(count)")
                    .monospacedDigit()
            }
        }
    }
}
