import OpenspotCore
import SwiftUI

struct ManageSectionHead: View {
    let model: SpotsModel
    let group: ManageGroup

    var body: some View {
        HStack(spacing: SpotTokens.manageRowPadding) {
            ManageSectionTitle(group: group, model: model)
            if group.updatesAll {
                ManageUpdateAll(model: model)
            }
        }
        .font(SpotType.settingsCap)
        .foregroundStyle(.secondary)
        .padding(.top, SpotTokens.manageHeadTop)
    }
}
