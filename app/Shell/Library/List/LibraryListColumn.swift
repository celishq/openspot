import OpenspotCore
import SwiftUI

struct LibraryListColumn: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        VStack(spacing: 0) {
            LibraryTabSegments(model: model)
            Group {
                switch model.library.shownLayout {
                case .icon:
                    LibraryGrid(model: model)
                case .list:
                    LibraryList(model: model)
                }
            }
            .modifier(LibraryStoreHold(model: model))
            LibraryListBar(model: model)
        }
        .environment(\.spotDrawsGlass, drawsGlass)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
