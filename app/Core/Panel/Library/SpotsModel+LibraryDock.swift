import Foundation

extension SpotsModel {
    public func keepLibrary(window content: CGRect) {
        placingLibrary { library.keep(window: content) }
    }

    public func keepLibraryPanel(corner: CGPoint) {
        placingLibrary { library.keep(panelCorner: corner) }
    }

    public func keepCanvas(pane: CGRect) {
        placingLibrary { host.snap { library.keep(canvas: pane) } }
    }

    func placingLibrary(_ edit: () -> Void) {
        let before = library.place.pane
        edit()
        guard libraryDock == .movingIn, library.place.pane != before else { return }
        host.fly(to: library.place.pane)
    }

    func enterLibrary() {
        asOnePress {
            guard arranging == .library, libraryDock == .away else { return }
            guard library.isPaneShown else { return fadeIntoLibrary() }
            host.fly(to: library.place.pane)
            change(.dock(isOpen: true), { libraryDock = .movingIn }, completion: { [self] in
                guard arranging == .library, libraryDock == .movingIn else { return }
                settleInLibrary()
            })
        }
    }

    private func fadeIntoLibrary() {
        change(.fade, { libraryDock = .faded }, completion: { [self] in
            if libraryDock == .faded { host.stow(true) }
        })
    }

    func settleInLibrary() {
        guard libraryDock != .inLibrary else { return }
        libraryDock = .inLibrary
        host.nextFrame { [self] in
            if libraryDock == .inLibrary { host.stow(true) }
        }
    }

    func leaveLibrary() -> LibraryDock {
        guard libraryDock != .away else { return .away }
        let next = libraryDock.leaving(isPaneShown: library.isPaneShown)
        if next == .movingOut { host.fly(to: library.place.pane) } else { host.land() }
        return next
    }

    func landFromLibrary() {
        guard libraryDock == .movingOut || libraryDock == .fadingOut else { return }
        let flew = libraryDock == .movingOut
        libraryDock = .away
        if flew { host.land() }
    }
}
