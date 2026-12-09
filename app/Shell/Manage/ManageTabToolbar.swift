import OpenspotCore
import SwiftUI

struct ManageTabToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarItem {
            Picker("Show", selection: Binding(get: { manage.tab }, set: { model.show(tab: $0) })) {
                ForEach(ManageTab.allCases, id: \.self) { tab in
                    Label(tab.title, systemImage: tab.symbol)
                        .help(tab.title)
                        .tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelStyle(.iconOnly)
            .fixedSize()
            .badge(manage.updateCount)
        }
        .hidden(!manage.listTools.contains(.tabs))
    }
}
