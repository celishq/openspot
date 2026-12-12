import OpenspotCore
import SwiftUI

struct LibraryDetails: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        Group {
            if model.library.choice.count > 1 {
                LibraryChoicePage(model: model)
            } else if model.library.pickedItem != nil {
                LibraryItemPage(model: model, drawsGlass: drawsGlass)
            } else {
                LibraryOverviewPage(model: model)
            }
        }
        .modifier(LibraryStoreHold(model: model))
        .contentMargins(.top, SpotTokens.libraryTop - SpotTokens.pageFormTop, for: .scrollContent)
        .environment(\.spotPageMargin, SpotTokens.libraryMargin)
        .environment(\.spotPageBar, false)
        .safeAreaBar(edge: .top, spacing: .zero) { Color.clear.frame(height: .zero) }
        .navigationTitle(model.library.pickedItem?.title ?? model.library.title)
    }
}
