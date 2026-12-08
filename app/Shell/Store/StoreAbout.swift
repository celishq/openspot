import OpenspotCore
import SwiftUI

struct StoreAbout: PageView {
    let store: Store
    let model: SpotsModel?
    let page: StorePage
    @State private var areFilesFolded = true
    @State private var allSigners: String?

    var body: some View {
        if model?.manage.pickedItem?.id != page.id {
            bare {
                StorePreview(store: store, model: model, page: page)
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
        }
        if let summary = page.summary {
            bare {
                Text(summary)
                    .font(SpotType.settingsPageLine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
        }
        if let warning = page.warning {
            Section {
                RemarkLine(remark: warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if !page.sentences.isEmpty {
            group("What It Can Do") {
                ForEach(page.sentences, id: \.words) { sentence in
                    Label {
                        Text(sentence.words)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: sentence.symbol)
                            .foregroundStyle(.secondary)
                            .frame(width: SpotTokens.storeMarkerWidth)
                    }
                }
            }
        }
        let item = model?.manage.pickedItem.flatMap { $0.id == page.id ? $0 : nil }
        group("Information") {
            informationRows(item?.facts ?? page.facts, signedLine: item?.signedLine ?? page.signedLine, page: page, allSigners: $allSigners)
            if page.button == .edited {
                HStack {
                    Spacer(minLength: 0)
                    Button("Revert…") { Task { await store.revert(page.id) } }
                }
            }
        }
        if !page.files.isEmpty {
            filesGroup(page.files, isFolded: $areFilesFolded)
        }
    }
}
