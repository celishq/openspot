import Foundation

extension SpotsModel {
    public func keepLibrary(window content: CGRect, top: CGFloat) {
        placingLibrary { library.keep(window: content, top: top) }
    }

    func placingLibrary(_ edit: () -> Void) {
        let before = library.place
        edit()
        guard libraryDock.isInLibrary, library.place != before else { return }
        host.dock(at: library.place)
    }

    func dockPanel() {
        asOnePress {
            guard arranging == .library else { return }
            guard library.isPaneShown else { return snap { hidePanel() } }
            guard libraryDock == .away || libraryDock == .hidden else { return }
            if libraryDock == .away { host.fly(to: library.place.pane) }
            change(.move, { libraryDock = .movingIn }, completion: { [self] in
                guard arranging == .library, libraryDock == .movingIn else { return }
                libraryDock = .docked
                host.dock(at: library.place)
            })
        }
    }

    func hidePanel() {
        guard libraryDock != .hidden else { return }
        host.dock(at: library.place)
        libraryDock = .hidden
    }

    func undockPanel() {
        guard libraryDock != .away else { return }
        host.undock(toward: libraryDock.isOverPane ? library.place.pane : nil)
    }

    func landFromLibrary() {
        guard libraryDock == .movingOut else { return }
        libraryDock = .away
        host.land()
    }
}
