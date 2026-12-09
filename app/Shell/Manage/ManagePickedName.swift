import OpenspotCore
import SwiftUI

struct ManagePickedName: View {
    let model: SpotsModel

    var body: some View {
        if let item = model.manage.pickedItem {
            HStack(spacing: SpotTokens.settingsGroupGap) {
                ManageItemIcon(model: model, item: item, side: SpotTokens.manageListIcon)
                Text(item.title)
                    .font(.headline)
                    .lineLimit(1)
            }
        }
    }
}
