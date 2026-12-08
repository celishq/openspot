import OpenspotCore
import SwiftUI

struct ManageTabBar: View {
    let model: SpotsModel

    var body: some View {
        let picked = model.manage.tab
        HStack(spacing: 0) {
            ForEach(ManageTab.allCases, id: \.self) { tab in
                ManageIconButton(title: tab.title, symbol: tab.symbol, isOn: tab == picked) {
                    model.show(tab: tab)
                }
            }
        }
    }
}
