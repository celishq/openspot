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

    public var isPaneLive: Bool {
        isHubOpen && hub.isPaneShown
    }

    public var isLookShown: Bool {
        shownPage == .look
    }

    var shownPage: SettingsPage.Section? {
        guard isHubOpen, case .page(let section)? = hub.pickedItem?.kind else { return nil }
        return section
    }

    func takePanePreview() {
        takeCardsPlay()
        if let pointed = hub.session.pointedPlace, pointed.spot != hub.picked { hub.session.pointedPlace = nil }
        let isOnLook = shownPage == .look
        if wasOnLook != isOnLook {
            wasOnLook = isOnLook
            if !isOnLook { host.keepWornPictures() }
        }
        if !isOnLook {
            if isPlayingLook { endLookMotion() }
            hub.session.pointedLook = nil
            dropLookCard()
        }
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
        if let look {
            if lookBase == nil { lookBase = LookBase(laid: laidOut ?? Theme.Layout(), held: heldLayout) }
            lay(look.layout)
            host.paint(look.colours, corners: look.layout.radius)
        } else if let base = lookBase {
            lookBase = nil
            lay(base.laid)
            heldLayout = base.held
            host.paint(takenTheme.colours, corners: base.laid.radius)
        }
    }
}
