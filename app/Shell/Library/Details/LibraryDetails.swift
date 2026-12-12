import OpenspotCore
import SwiftUI

struct LibraryDetails: View {
    let model: SpotsModel

    var body: some View {
        Group {
            if model.library.choice.count > 1 {
                LibraryChoicePage(model: model)
            } else if model.library.pickedItem != nil {
                LibraryItemPage(model: model)
            } else {
                LibraryOverviewPage(model: model)
            }
        }
        .modifier(LibraryStoreHold(model: model))
        .contentMargins(.top, SpotTokens.libraryTop - SpotTokens.pageFormTop, for: .scrollContent)
        .environment(\.spotPageMargin, SpotTokens.libraryMargin)
        .environment(\.spotPageBar, false)
    }
}
