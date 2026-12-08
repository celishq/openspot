import OpenspotCore
import SwiftUI

struct ManageView: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        VStack(spacing: 0) {
            switch model.manage.shownLayout {
            case .icon:
                ManageGrid(model: model)
            case .list:
                ManageList(model: model)
            }
        }
        .environment(\.spotDrawsGlass, drawsGlass)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { ManageHideDrop(manage: model.manage) }
    }
}
