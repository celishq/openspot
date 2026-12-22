import Foundation

extension SpotsModel {
    public func preview(_ look: ListedTheme?) {
        asOnePress {
            revealingPane {
                hub.session.pointedLook = shownPage == .look ? look : nil
                takePanePreview()
            }
        }
    }

    public func showDemo(of type: Thing.ContentType) {
        asOnePress {
            revealingPane {
                guard type != demoType else { return }
                demoType = type
                takePanePreview()
            }
        }
    }

    func revealingPane(_ act: () -> Void) {
        let before = panePreview
        act()
        takePick()
        guard isHubOpen, !hub.isPaneShown, panePreview != before, panePreview?.isInPane == true else { return }
        showPane(true)
    }

    var shownPage: SettingsPage.Section? {
        guard isHubOpen, case .page(let section)? = hub.pickedItem?.kind else { return nil }
        return section
    }

    func takePanePreview() {
        if let pointed = hub.session.pointedPlace, pointed.spot != hub.picked { hub.session.pointedPlace = nil }
        if shownPage != .look { hub.session.pointedLook = nil }
        let next = isHubOpen ? PanePreview(of: hub.pickedItem, pointed: hub.session.pointedPlace?.row, alias: hub.picked.flatMap(openedAlias), demo: demoType, look: hub.session.pointedLook) : nil
        let last = panePreview
        guard next != last else { return takeDemoMenu() }
        panePreview = next
        if case .place(_, let preview)? = last { endPlacePreview(preview) }
        if case .alias? = last, placeDemo != nil { placeDemo = nil }
        if case .place(let id, let preview)? = next { showPlacePreview(preview, of: id) }
        if case .alias(let id, let word)? = next { placeDemo = aliasDemo(of: word, for: id) }
        if case .look(let look)? = next { paint(look) } else if case .look? = last { paint(nil) }
        takeMenuDemo()
    }

    private func paint(_ look: ListedTheme?) {
        let corners = look?.layout.radius ?? (laidOut ?? Theme.Layout()).radius
        SpotTokens.take(SpotTokens.layout.with(radius: corners))
        host.paint(look?.colours ?? takenTheme.colours, corners: corners)
    }
}
