import OpenspotCore
import SwiftUI

struct HubDetails: View {
    let model: SpotsModel

    var body: some View {
        Group {
            if let opening = model.hub.opening {
                HubOpeningPage(opening: opening)
            } else {
                page.modifier(HubStoreHold(model: model))
            }
        }
        .contentMargins(.top, SpotTokens.hubTop - SpotTokens.pageFormTop, for: .scrollContent)
        .environment(\.spotPageMargin, SpotTokens.hubMargin)
        .environment(\.spotPageBar, false)
    }

    @ViewBuilder
    private var page: some View {
        if model.hub.choice.count > 1 {
            HubChoicePage(model: model)
        } else if model.hub.pickedItem != nil {
            HubItemPage(model: model)
        } else {
            HubOverviewPage(model: model)
        }
    }
}
