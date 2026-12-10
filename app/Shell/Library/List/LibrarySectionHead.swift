import OpenspotCore
import SwiftUI

struct LibrarySectionHead: View {
    let model: SpotsModel
    let group: LibraryGroup

    var body: some View {
        LibrarySectionTitle(group: group, model: model)
        .font(SpotType.settingsCap)
        .foregroundStyle(.secondary)
        .padding(.top, SpotTokens.libraryHeadTop)
    }
}
