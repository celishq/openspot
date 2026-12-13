import Foundation

extension SpotsModel {
    public func keepHub(window content: CGRect) {
        hub.keep(window: content)
    }

    public func keepHubPanel(corner: CGPoint) {
        hub.keep(panelCorner: corner)
    }

    public func keepCanvas(pane: CGRect) {
        host.snap { hub.keep(canvas: pane) }
    }

    func dock() {
        asOnePress {
            guard isHubOpen, hubDock == .away else { return }
            guard hub.isPaneShown else {
                hubDock = .inHub
                return host.stow(true)
            }
            host.dock(at: hub.dockFrame)
            dockFlights += 1
            let flight = dockFlights
            snap { hubDock = .movingIn }
            host.fly(isOpen: true) { [self] in
                guard flight == dockFlights, isHubOpen, hubDock == .movingIn else { return }
                settleDock()
            }
        }
    }

    func fillHub() {
        asOnePress {
            guard isHubOpen, !hub.isFilled else { return }
            snap { hub.isFilled = true }
            host.nextFrame { [self] in
                guard isHubOpen, hub.isFilled else { return }
                isCopyDrawn = true
                handOver()
            }
        }
    }

    func settleDock() {
        guard hubDock == .movingIn || hubDock == .landed else { return }
        guard hub.isPaneShown else {
            hubDock = .inHub
            return host.stow(true)
        }
        hubDock = .landed
        handOver()
    }

    private func handOver() {
        asOnePress {
            guard hubDock == .landed, isCopyDrawn else { return }
            hubDock = .inHub
            host.stow(true)
        }
    }

    func undock() -> HubDock {
        guard hubDock != .away else { return .away }
        let next = hubDock.leaving(isPaneShown: hub.isPaneShown)
        if next == .away { host.undock() } else { host.dock(at: hub.dockFrame) }
        return next
    }

    func endUndock() {
        guard hubDock == .movingOut else { return }
        hubDock = .away
        host.undock()
    }
}
