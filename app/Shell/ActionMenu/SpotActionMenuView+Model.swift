import OpenspotCore

extension SpotActionMenuView {
    init(of model: SpotsModel, menu: ActionMenu, frame: ActionMenuFrame, isSettled: Bool = true) {
        self.init(
            menu: menu, frame: frame, isSettled: isSettled,
            act: { model.act(of: $0) },
            onPress: { model.pressMenu(row: $0) },
            onPoint: { model.point(at: .menuRow($0)) },
            onSearch: { model.searchMenu($0) },
            onBack: { model.leaveNumber() },
            onMove: { model.moveMenuRow($0, to: $1) },
            selection: { model.menuSession?.menu.selected ?? 0 }
        )
    }
}
