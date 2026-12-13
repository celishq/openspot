import OpenspotCore
import SwiftUI

struct HubAbout: PageView {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        let store = model.hubStore
        let page = store?.about.flatMap { $0.id == item.id ? $0 : nil }
        if let page {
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
            } header: {
                VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
                    Text("About")
                        .modifier(GroupHead())
                    if let summary = page.summary {
                        Text(summary)
                            .font(SpotType.settingsPageLine)
                            .foregroundStyle(.primary)
                            .textCase(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            canDoGroup(page)
        }
        if let state = item.publishState {
            Section {
                LabeledContent("In the Store") {
                    VStack(alignment: .trailing) {
                        Text(state.title)
                        if let reason = state.reason {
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
