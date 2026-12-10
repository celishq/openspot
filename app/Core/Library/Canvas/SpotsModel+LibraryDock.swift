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
        let before = library.dockFrame
        edit()
        guard libraryDock == .movingIn, library.dockFrame != before else { return }
        host.dock(at: library.dockFrame)
    }

    func dock() {
        asOnePress {
            guard isLibraryOpen else { return }
            if libraryDock == .movingIn { return settleDock() }
            guard libraryDock == .away else { return }
            guard library.isPaneShown else { return fadeDock() }
            host.dock(at: library.dockFrame)
            change(.dock(isOpen: true), { libraryDock = .movingIn }, completion: { [self] in
                guard isLibraryOpen, libraryDock == .movingIn else { return }
                settleDock()
            })
        }
    }

    private func fadeDock() {
        change(.fade, { libraryDock = .faded }, completion: { [self] in
            if libraryDock == .faded { host.stow(true) }
        })
    }

    func settleDock() {
        guard libraryDock != .inLibrary else { return }
        libraryDock = .inLibrary
        host.nextFrame { [self] in
            if libraryDock == .inLibrary { host.stow(true) }
        }
    }

    func undock() -> LibraryDock {
        guard libraryDock != .away else { return .away }
        let next = libraryDock.leaving(isPaneShown: library.isPaneShown)
        if next == .movingOut { host.dock(at: library.dockFrame) } else { host.undock() }
        return next
    }

    func endUndock() {
        guard libraryDock == .movingOut else { return }
        libraryDock = .away
        host.undock()
    }
}
