import OpenspotCore
import SwiftUI

struct LibraryTabSwitch: View {
    let model: SpotsModel

    var body: some View {
        let tabs = LibraryTab.allCases
        SpotSegments("Show", selection: Binding(get: { model.library.tab }, set: { model.show(tab: $0) }), options: tabs.map { ($0.title, $0) }, symbols: tabs.map(\.symbol), fills: true)
            .controlSize(.large)
            .padding(.horizontal, SpotTokens.settingsAccountInset)
            .padding(.top, SpotTokens.libraryTop)
            .padding(.bottom, SpotTokens.settingsAccountInset)
    }
}
