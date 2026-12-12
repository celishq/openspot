import OpenspotCore
import SwiftUI

struct LibraryTabSegments: View {
    let model: SpotsModel

    var body: some View {
        let library = model.library
        Picker("Show", selection: Binding(get: { library.tab }, set: { model.show(tab: $0) })) {
            ForEach(LibraryTab.allCases, id: \.self) { tab in
                Label(tab.title, systemImage: tab.symbol)
                    .help(tab.title)
                    .tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelStyle(.titleAndIcon)
        .labelsHidden()
        .controlSize(.large)
        .frame(maxWidth: .infinity)
        .badge(library.updateCount)
        .padding(SpotTokens.settingsAccountInset)
    }
}
