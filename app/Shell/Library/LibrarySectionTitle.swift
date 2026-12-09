import OpenspotCore
import SwiftUI

struct LibrarySectionTitle: View {
    let group: LibraryGroup
    var model: SpotsModel?

    var body: some View {
        HStack(spacing: SpotTokens.libraryRowPadding) {
            if let model {
                Button { model.fold(group.id) } label: {
                    HStack(spacing: SpotTokens.libraryRowPadding) {
                        Image(systemName: group.isFolded ? "chevron.right" : "chevron.down")
                            .foregroundStyle(.tertiary)
                            .frame(width: SpotTokens.libraryListIcon)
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
        }
    }
}
