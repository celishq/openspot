import OpenspotCore
import SwiftUI

struct ManageHideDrop: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        LibraryCover(shown: model.manage.hidesOnDrop ? true : nil, area: model.manage.dropArea(in: size)) { _ in
            ManageHideCapsule(isOver: model.isOverHideDrop)
        }
    }
}
