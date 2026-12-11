import Foundation

extension SpotsModel {
    public func keepLibrary(window content: CGRect) {
        library.keep(window: content)
    }

    public func keepLibraryPanel(corner: CGPoint) {
        library.keep(panelCorner: corner)
    }

    public func keepCanvas(pane: CGRect) {
        host.snap { library.keep(canvas: pane) }
    }

    func dock() {
        asOnePress {
            guard isLibraryOpen, libraryDock == .away else { return }
            guard library.isPaneShown else {
                libraryDock = .inLibrary
                return host.stow(true)
            }
            host.dock(at: library.dockFrame)
            dockFlights += 1
            let flight = dockFlights
            snap { libraryDock = .movingIn }
            host.fly(isOpen: true) { [self] in
                guard flight == dockFlights, isLibraryOpen, libraryDock == .movingIn else { return }
                settleDock()
            }
        }
    }

    func fillLibrary() {
        asOnePress {
            guard isLibraryOpen, !library.isFilled else { return }
            snap { library.isFilled = true }
            if libraryDock == .inLibrary, library.isPaneShown { host.stow(true) }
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
