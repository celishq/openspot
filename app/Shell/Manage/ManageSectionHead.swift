import OpenspotCore
import SwiftUI

struct ManageSectionHead: View {
    let model: SpotsModel
    let group: ManageGroup

    var body: some View {
        ManageSectionTitle(group: group, model: model)
            .font(SpotType.settingsCap)
            .foregroundStyle(.secondary)
            .padding(.top, SpotTokens.manageHeadTop)
    }
}
