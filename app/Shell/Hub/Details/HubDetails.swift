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
        if model.hub.selection.choice.count > 1 {
            HubChoicePage(model: model)
        } else if let item = model.hub.pageItem {
            HubItemPage(model: model, item: item)
        } else {
            HubOverviewPage(model: model)
        }
    }
}
