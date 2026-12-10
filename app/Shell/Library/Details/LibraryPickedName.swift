import OpenspotCore
import SwiftUI

struct LibraryPickedName: View {
    let model: SpotsModel

    var body: some View {
        if let item = model.library.pickedItem {
            HStack(spacing: SpotTokens.settingsGroupGap) {
                LibraryItemIcon(model: model, item: item, side: SpotTokens.libraryListIcon)
                Text(item.title)
                    .font(.headline)
                    .lineLimit(1)
            }
        }
    }
}
