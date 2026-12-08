import OpenspotCore
import SwiftUI

struct ManageStorePage: View {
    let model: SpotsModel
    let item: ManageItem
    @State private var scroll = PageScroll()

    var body: some View {
        PageForm(scroll: scroll, page: item.id, visit: 0, target: nil) {
            ManageHeader(model: model, item: item)
            ManageAbout(model: model, id: item.id)
        }
    }
}
