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
            .overlay(alignment: .topTrailing) {
                if manage.updateCount > 0 {
                    Circle()
                        .fill(SpotTheme.settingsBadge)
                        .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                        .accessibilityLabel("Updates")
                }
            }
        }
    }
}
