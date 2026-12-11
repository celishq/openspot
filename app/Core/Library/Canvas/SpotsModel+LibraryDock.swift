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
        edit()
        guard libraryDock == .movingIn, !isBending else { return }
        isBending = true
        host.nextFrame { [self] in
            isBending = false
            guard libraryDock == .movingIn, library.dockFrame != dockedAt else { return }
            dockedAt = library.dockFrame
            host.dock(at: library.dockFrame)
        }
    }

    func dock() {
        asOnePress {
            guard isLibraryOpen, libraryDock == .away else { return }
            guard library.isPaneShown else {
                libraryDock = .inLibrary
                return host.stow(true)
            }
            dockedAt = library.dockFrame
            host.dock(at: library.dockFrame)
            dockFlights += 1
            let flight = dockFlights
            change(.dock(isOpen: true), { libraryDock = .movingIn }, completion: { [self] in
                guard flight == dockFlights, isLibraryOpen, libraryDock == .movingIn else { return }
                settleDock()
            })
        }
    }

    func settleDock() {
        guard libraryDock != .inLibrary else { return }
        libraryDock = .inLibrary
        if library.isFilled || !library.isPaneShown { host.stow(true) }
    }

    func undock() -> LibraryDock {
        guard libraryDock != .away else { return .away }
        let next = libraryDock.leaving(isPaneShown: library.isPaneShown)
        if next == .away { host.undock() } else { host.dock(at: library.dockFrame) }
        return next
    }

    func endUndock() {
        guard libraryDock == .movingOut else { return }
        libraryDock = .away
        host.undock()
    }
}
