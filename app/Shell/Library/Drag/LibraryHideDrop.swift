import OpenspotCore
import SwiftUI

struct LibraryHideDrop: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        LibraryCover(shown: model.library.session.showsHideDrop ? true : nil, area: model.library.dropArea(in: size)) { _ in
            LibraryHideCapsule(isOver: model.isOverHideDrop)
        }
    }
}
