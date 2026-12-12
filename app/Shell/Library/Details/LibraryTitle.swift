import OpenspotCore
import SwiftUI

struct LibraryTitle: View {
    let model: SpotsModel

    var body: some View {
        Text(model.library.pickedItem?.title ?? model.library.title)
            .font(SpotType.windowTitle)
            .lineLimit(1)
            .padding(.leading, SpotTokens.libraryTitleLead)
    }
}
