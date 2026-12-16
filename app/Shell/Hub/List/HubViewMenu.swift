import OpenspotCore
import SwiftUI

struct HubViewMenu: View {
    let model: SpotsModel

    var body: some View {
        let hub = model.hub
        Menu {
            ForEach([(HubLayout.list, KeyEquivalent("1")), (.icon, "2")], id: \.0) { layout, key in
                Toggle(isOn: Binding(get: { hub.shownLayout == layout }, set: { _ in model.show(layout: layout) })) {
                    Label("View as \(layout.title)", systemImage: layout.symbol)
                }
                .keyboardShortcut(key, modifiers: .command)
            }
            Divider()
            Picker("Group By", selection: Binding(get: { hub.grouping }, set: { model.show(grouping: $0) })) {
                ForEach(HubGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
        } label: {
            HubFootLabel(symbol: hub.shownLayout.symbol, isMenu: true)
        }
        .fixedSize()
        .accessibilityLabel("View")
        .disabled(!hub.offersLayouts)
        .help("View")
    }
}
