import OpenspotCore
import SwiftUI

struct ManageHeader: PageView {
    let model: SpotsModel
    let item: ManageItem

    var body: some View {
        title(.card, ManageItemIcon(model: model, item: item, side: SpotTokens.settingsCompactTile), item.title, item.line) {
            if let offer = item.offer {
                Button(offer.title) { model.takeOffer() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
