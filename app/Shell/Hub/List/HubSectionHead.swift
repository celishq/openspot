import OpenspotCore
import SwiftUI

struct HubSectionHead: View {
    let model: SpotsModel
    let group: HubGroup

    var body: some View {
        HubSectionTitle(group: group, model: model)
        .font(SpotType.settingsCap)
        .foregroundStyle(.secondary)
        .padding(.top, SpotTokens.hubHeadTop)
    }
}
