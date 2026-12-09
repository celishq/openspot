import Foundation

extension SpotsModel {
    public func preview(_ look: ListedTheme?) {
        asOnePress { revealingPane { preview(look: shownPage == .look ? look : nil) } }
    }

    private func preview(look: ListedTheme?) {
        let corners = look?.layout.radius ?? (laidOut ?? Theme.Layout()).radius
        guard look?.colours != previewedLook || corners != SpotTokens.layout.radius else { return }
        previewedLook = look?.colours
        SpotTokens.take(SpotTokens.layout.with(radius: corners))
        host.paint(look?.colours ?? takenTheme.colours, corners: corners)
    }

    public func showDemo(of type: Thing.ContentType) {
        asOnePress {
            revealingPane {
                guard type != demoType else { return }
                demoType = type
                takePagePreview()
            }
        }
    }

    var shownPage: SettingsPage.Section? {
        guard arranging == .full, case .page(let section)? = manage.pickedItem?.kind else { return nil }
        return section
    }

    private var demoOrder: ContextMenuOrder? {
        if shownPage == .contextMenu { return contextMenuOrders.first { $0.type == demoType } ?? contextMenuOrders.first }
        guard let place = previewedPlace, place.preview == .contextMenu else { return nil }
        return contextMenuOrders.first { $0.actions.contains { action in
            if case .take(let spot, _) = action.action.kind { spot == place.spot } else { false }
        } }
    }

    func takePagePreview() {
        if shownPage != .look { preview(look: nil) }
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
    }

    func takeDemoMenu() {
        guard let demo = menuDemo, let order = demoOrder else { return }
        let menu = ActionMenu.preview(of: order)
        if demo.type != order.type || demo.menu != menu { menuDemo = MenuDemo(type: order.type, menu: menu, isGrown: demo.isGrown) }
    }
}
