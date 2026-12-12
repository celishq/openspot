import OpenspotCore
import SwiftUI

struct LibraryTitle: View {
    let model: SpotsModel

    var body: some View {
        Text(model.library.pickedItem?.title ?? model.library.title)
            .font(.headline)
            .lineLimit(1)
    }
}
