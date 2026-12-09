import OpenspotCore
import SwiftUI

struct ManageSectionTitle: View {
    let group: ManageGroup

    var body: some View {
        HStack(spacing: SpotTokens.manageRowPadding) {
            Text(group.title)
            Spacer(minLength: 0)
            if let count = group.count {
                Text("\(count)")
                    .monospacedDigit()
            }
            if let note = group.note {
                Image(systemName: "info.circle")
                    .foregroundStyle(.secondary)
                    .help(note)
                    .accessibilityLabel(note)
            }
        }
    }
}
