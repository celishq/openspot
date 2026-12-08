import OpenspotCore
import SwiftUI

struct ManageView: View {
    let model: SpotsModel

    var body: some View {
        HStack(spacing: 0) {
            ManageSidebar(model: model)
                .frame(width: SpotTokens.manageSidebar)
            Divider()
            VStack(spacing: 0) {
                ManageToolbar(model: model)
                    .frame(height: SpotTokens.manageToolbar)
                Divider()
                if model.manage.isGrid {
                    ZStack {
                        ManageGrid(model: model)
                            .spotShown(model.manage.opened == nil)
                            .allowsHitTesting(model.manage.opened == nil)
                        if model.manage.opened != nil {
                            ManageDetails(model: model)
                                .background(SpotTheme.window)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HStack(spacing: 0) {
                        if model.manage.place != .account {
                            ManageList(model: model)
                                .frame(width: SpotTokens.manageList)
                            Divider()
                        }
                        ManageDetails(model: model)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
        .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
        .environment(\.spotDrawsGlass, false)
    }
}
