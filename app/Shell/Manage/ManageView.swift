import OpenspotCore
import SwiftUI

struct ManageView: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        VStack(spacing: 0) {
            ManageFilter(model: model)
            switch model.manage.shownLayout {
            case .icon:
                ManageGrid(model: model)
            case .list:
                ManageList(model: model)
            case .gallery:
                ManageGallery(model: model)
            }
        }
        .environment(\.spotDrawsGlass, drawsGlass)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model] rect in
            model.manage.keep(bounds: rect)
        }
    }
}
