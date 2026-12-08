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
        .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
        .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
        .environment(\.spotDrawsGlass, false)
    }
}
