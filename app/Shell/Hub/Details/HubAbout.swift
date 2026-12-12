import OpenspotCore
import SwiftUI

struct HubAbout: PageView {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        let store = model.hubStore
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
                HubFactStrip(model: model, id: page.id, facts: page.storeFacts, showsRuns: false)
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
        if let standing = item.standingInStore {
            Section {
                LabeledContent("In the Store") {
                    VStack(alignment: .trailing) {
                        Text(standing.title)
                        if let reason = standing.reason {
                            Text(reason)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }
}
