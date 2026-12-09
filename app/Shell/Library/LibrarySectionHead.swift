import OpenspotCore
import SwiftUI

struct LibrarySectionHead: View {
    let model: SpotsModel
    let group: LibraryGroup

    var body: some View {
        HStack(spacing: SpotTokens.libraryRowPadding) {
            LibrarySectionTitle(group: group, model: model)
            if group.updatesAll {
                LibraryUpdateAll(model: model)
            }
        }
        .font(SpotType.settingsCap)
        .foregroundStyle(.secondary)
        .padding(.top, SpotTokens.libraryHeadTop)
    }
}
