import OpenspotCore
import SwiftUI

struct StoreAbout: PageView {
    let store: Store
    let page: StorePage

    var body: some View {
        bare {
            ReadmeView(blocks: page.shown, readme: page.readme.text, name: page.spot.name)
                .padding(.bottom, SpotTokens.settingsHeadingGap)
        }
        if let warning = page.warning {
            Section {
                RemarkLine(remark: warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        canDoGroup(page)
        if page.button == .edited {
            Section {
                HStack {
                    Text("Edited by you, so updates wait")
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Button("Revert…") { Task { await store.revert(page.id) } }
                }
            }
        }
    }
}
