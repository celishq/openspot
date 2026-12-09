import OpenspotCore
import SwiftUI

struct ManageTabToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarItemGroup {
            ForEach(ManageTab.allCases, id: \.self) { tab in
                ManageIconButton(title: tab.title, symbol: tab.symbol, isOn: manage.tab == tab) { model.show(tab: tab) }
                    .overlay(alignment: .topTrailing) {
                        if tab == .store, manage.updateCount > 0 {
                            Circle()
                                .fill(SpotTheme.settingsBadge)
                                .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                                .accessibilityLabel("Updates")
                        }
                    }
            }
        }
    }
}
