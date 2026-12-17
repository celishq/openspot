import Foundation

extension SpotsModel {
    private var demoOrder: ContextMenuOrder? {
        if isPlayingLook { return contextMenuOrders.first }
        switch panePreview {
        case .menu(let type)?:
            return contextMenuOrders.first { $0.type == type } ?? contextMenuOrders.first
        case .place(let id, .menu)?:
            return contextMenuOrders.first { $0.actions.contains { action in
                if case .take(let spot, _) = action.action.kind { spot == id } else { false }
            } }
        default:
            return nil
        }
    }

    func takeMenuDemo() {
        guard let order = demoOrder else {
            if menuDemo != nil { menuDemo = nil }
            return
        }
        guard menuDemo == nil else { return takeDemoMenu() }
        menuDemo = MenuDemo(type: order.type, menu: ActionMenu.preview(of: order))
        host.nextFrame { [weak self] in self?.growDemo() }
    }

    private func growDemo() {
        guard menuDemo?.isGrown == false else { return }
        change(.grow(isOpen: true)) { menuDemo?.isGrown = true }
        if isPlayingLook { lookMotion.after(.seconds(MotionTokens.grow + MotionTokens.lookHold)) { [weak self] in self?.closeLookMotion() } }
    }

    func takeDemoMenu() {
        guard let demo = menuDemo, let order = demoOrder else { return }
        let menu = ActionMenu.preview(of: order)
        if demo.type != order.type || demo.menu != menu { menuDemo = MenuDemo(type: order.type, menu: menu, isGrown: demo.isGrown) }
    }
}
