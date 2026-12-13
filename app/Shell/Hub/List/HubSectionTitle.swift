import OpenspotCore
import SwiftUI

struct HubSectionTitle: View {
    let group: HubGroup
    let model: SpotsModel

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            Text(group.title)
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
        .font(SpotType.hubHead)
        .foregroundStyle(.secondary)
    }
}
