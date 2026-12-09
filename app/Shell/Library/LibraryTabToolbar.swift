import OpenspotCore
import SwiftUI

struct LibraryTabToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let library = model.library
        ToolbarItem {
            Picker("Show", selection: Binding(get: { library.tab }, set: { model.show(tab: $0) })) {
                ForEach(LibraryTab.allCases, id: \.self) { tab in
                    Label(tab.title, systemImage: tab.symbol)
                        .help(tab.title)
                        .tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelStyle(.iconOnly)
            .fixedSize()
            .badge(library.updateCount)
        }
        .hidden(!library.isListShown)
    }
}
