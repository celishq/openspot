import OpenspotCore
import SwiftUI

struct LibraryListColumn: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        Group {
            switch model.library.shownLayout {
            case .icon:
                LibraryGrid(model: model)
            case .list:
                LibraryList(model: model)
            }
        }
        .modifier(LibraryStoreHold(model: model))
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) { LibraryTabSwitch(model: model) }
        .safeAreaBar(edge: .bottom) { LibraryListBar(model: model) }
        .environment(\.spotDrawsGlass, drawsGlass)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
