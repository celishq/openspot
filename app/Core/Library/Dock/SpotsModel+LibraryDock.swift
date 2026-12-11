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
            host.nextFrame { [self] in
                guard isLibraryOpen, library.isFilled else { return }
                isCopyDrawn = true
                handOver()
            }
        }
    }

    func settleDock() {
        guard libraryDock == .movingIn || libraryDock == .landed else { return }
        guard library.isPaneShown else {
            libraryDock = .inLibrary
            return host.stow(true)
        }
        libraryDock = .landed
        handOver()
    }

    private func handOver() {
        asOnePress {
            guard libraryDock == .landed, isCopyDrawn else { return }
            libraryDock = .inLibrary
            host.stow(true)
        }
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
