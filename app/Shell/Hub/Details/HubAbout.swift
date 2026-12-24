import OpenspotCore
import SwiftUI

struct HubAbout: PageView {
    let model: SpotsModel
    let item: HubListItem
    @State private var openID: String?

    var body: some View {
        let store = model.hubStore
        let page = store?.installedPage.flatMap { $0.id == item.id ? $0 : nil }
        if let page {
            if page.history.isSigned {
                SignedHistorySection(history: page.history)
                    .id(["signed", page.id])
            }
            Section {
                FactStrip(page: page)
                if item.isEdited, let store {
                    HStack {
                        Text("Edited by you, so updates wait")
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Button("Revert…") { Task { await store.revert(item.id) } }
                    }
                }
            } header: {
                let showsMore = openID == page.id
                GroupHead("About", line: showsMore ? page.summary : nil) {} link: {
                    GroupLink(showsMore ? "Show Less" : "Show More") { openID = showsMore ? nil : page.id }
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
