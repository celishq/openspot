import OpenspotCore
import SwiftUI

struct ManageTabBar: View {
    let model: SpotsModel

    var body: some View {
        Picker("Page", selection: Binding(get: { model.manage.tab }, set: { model.show(tab: $0) })) {
            ForEach(ManageTab.allCases, id: \.self) { tab in
                Label(tab.title, systemImage: tab.symbol)
                    .help(tab.title)
                    .tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .help("Page")
    }
}
