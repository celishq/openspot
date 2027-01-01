import OpenspotCore
import SwiftUI

struct FloatMenuView: View {
    let model: SpotsModel
    let onPlace: (CGRect) -> Void

    var body: some View {
        if let menu = model.menu, case .float = model.menuHome, let frame = model.menuFrame {
            let outline = SpotRoundShape(radius: SpotActionMenuView.radius)
            SpotActionMenuView(menu: menu, frame: frame, act: { model.act(of: $0) }, onPress: { model.pressMenu(row: $0) }, onPoint: { model.point(at: .menuRow($0)) }, onSearch: { model.searchMenu($0) }, onBack: { model.leaveNumber() }, onMove: { model.moveMenuRow($0, to: $1) }, selection: { model.menuSession?.menu.selected ?? 0 })
                .equatable()
                .spotGlass(in: outline)
                .environment(\.spotIsShown, true)
                .onChange(of: frame.rect(of: menu), initial: true) { _, place in onPlace(place) }
        }
    }
}
