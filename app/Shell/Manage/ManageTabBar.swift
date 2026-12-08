import OpenspotCore
import SwiftUI

struct ManageTabBar: View {
    let model: SpotsModel

    var body: some View {
        ManageSwitch(title: "Page", options: ManageTab.allCases.map { ($0.title, $0.symbol, $0) }, selection: model.manage.tab) {
            model.show(tab: $0)
        }
    }
}
