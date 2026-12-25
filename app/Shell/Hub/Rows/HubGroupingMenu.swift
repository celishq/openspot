import OpenspotCore
import SwiftUI

struct HubGroupingMenu: View {
    let model: SpotsModel

    var body: some View {
        let hub = model.hub
        Menu {
            Picker("Group By", selection: Binding(get: { hub.grouping }, set: { model.show(grouping: $0) })) {
                ForEach(HubGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HubFootLabel(symbol: "list.bullet", isMenu: true)
        }
        .fixedSize()
        .accessibilityLabel("Group By")
        .disabled(!hub.offersGrouping)
        .help("Group By")
    }
}
