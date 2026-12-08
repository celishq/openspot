import OpenspotCore
import SwiftUI

struct ManageAbout: PageView {
    let model: SpotsModel
    let item: ManageItem
    @State private var areFilesFolded = true
    @State private var allSigners: String?

    var body: some View {
        let isOpen = model.manage.isAboutOpen
        let store = model.arrangeStore
        let page = store?.page.flatMap { $0.id == item.id ? $0 : nil }
        disclosed("Information", isOpen: Binding(get: { isOpen }, set: { _ in model.toggleAbout() })) {
            informationRows(item.facts, signedLine: item.signedLine, page: page, allSigners: $allSigners)
            if item.isEdited, let store {
                HStack {
                    Spacer(minLength: 0)
                    Button("Revert…") { Task { await store.revert(item.id) } }
                }
            }
        }
        if isOpen, let page, !page.files.isEmpty {
            filesGroup(page.files, isFolded: $areFilesFolded)
        }
    }
}
