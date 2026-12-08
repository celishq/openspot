import Foundation

extension SpotsModel {
    public func preview(_ look: ListedTheme?) {
        asOnePress {
            let next = shownPage == .look ? look?.colours : nil
            guard next != previewedLook else { return }
            previewedLook = next
            host.paint(next ?? takenTheme.colours)
        }
    }

    public func showDemo(of type: Thing.ContentType) {
        asOnePress {
            guard type != demoType else { return }
            demoType = type
            takePagePreview()
        }
    }

    var shownPage: SettingsPage.Section? {
        guard arranging == .full, case .page(let section)? = manage.pickedItem?.kind else { return nil }
        return section
    }

    func takePagePreview() {
        let page = shownPage
        if page != .look, previewedLook != nil {
            previewedLook = nil
            host.paint(takenTheme.colours)
        }
        guard page == .contextMenu, let order = contextMenuOrders.first(where: { $0.type == demoType }) ?? contextMenuOrders.first else {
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
    }

    func takeDemoMenu() {
        guard let demo = menuDemo, let order = contextMenuOrders.first(where: { $0.type == demoType }) ?? contextMenuOrders.first else { return }
        let menu = ActionMenu.preview(of: order)
        if demo.type != order.type || demo.menu != menu { menuDemo = MenuDemo(type: order.type, menu: menu, isGrown: demo.isGrown) }
    }
}
