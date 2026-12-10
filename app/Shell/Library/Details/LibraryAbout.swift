import OpenspotCore
import SwiftUI

struct LibraryAbout: PageView {
    let model: SpotsModel
    let item: LibraryListItem

    var body: some View {
        let store = model.libraryStore
        let page = store?.about.flatMap { $0.id == item.id ? $0 : nil }
        bare {
            VStack(alignment: .leading, spacing: SpotTokens.settingsHeadingGap) {
                Text("About")
                    .font(SpotType.settingsGroup)
                if let summary = page?.summary {
                    Text(summary)
                        .font(SpotType.settingsPageLine)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, SpotTokens.settingsHeadingGap)
        }
        if let page {
            canDoGroup(page)
            Section {
                LibraryFactStrip(model: model, id: page.id, facts: page.storeFacts, showsRuns: false)
                if item.isEdited, let store {
                    HStack {
                        Text("Edited by you, so updates wait")
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Button("Revert…") { Task { await store.revert(item.id) } }
                    }
                }
            }
        }
    }
}
