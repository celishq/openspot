import Foundation

extension SpotsModel {
    public func arrange(at tab: HubTab = .spots) {
        asOnePress {
            if isPanelOverHub {
                returnToHub()
                host.showHub(true)
                show(tab: tab)
                return
            }
            guard !isHubOpen else { return }
            if openSheetID != nil { closeSheet(moving: false) }
            showWindow()
            if !hub.isPlaced { readColumns() }
            begin(.hub, at: tab)
        }
    }

    public func reopenHub(at tab: HubTab?) {
        arrange(at: tab ?? hub.tab)
    }

    func showHubWindow(at tab: HubTab) {
        openHub(at: tab)
        if hub.isFilled { hub.isFilled = false }
        if hub.paneStill != nil { hub.paneStill = nil }
        host.showHub(true)
        host.standAside(true)
        host.nextFrame { [self] in fillHub() }
    }

    @discardableResult
    public func raisePanel() -> Bool {
        asOnePress {
            guard isHubOpen else { return false }
            leaveMenu()
            stopDragWait()
            hub.settlePane()
            saveColumns()
            snap { hub.paneStill = .taking }
            let still = host.paneStill()
            leave(motion: nil) {
                hubState = .underPanel
                hub.paneStill = still.map(PaneStill.taken)
            }
            isRaising = true
            return true
        }
    }

    func bringPanel() {
        if isHubOpen { raisePanel() } else { endArranging(moving: false) }
    }

    public func returnToHub() {
        guard isPanelOverHub else { return }
        panelWillHide()
    }

    func lowerPanel() {
        if openSheetID != nil { closeSheet(moving: false) }
        if form != nil { form = nil }
        snap {
            hubState = .front
            hub.paneStill = nil
            query = ""
            selection = .card(0)
            forgetArrangements()
            updateVisible()
        }
        takePanePreview()
        host.standAside(true)
    }

    public func closeHub(givesPanel: Bool = false) {
        asOnePress {
            switch hubState {
            case .closed:
                return
            case .underPanel:
                hubState = .closed
                hub.paneStill = nil
                hub.close()
                host.showHub(false)
                closeHubData()
                readHubAhead()
            case .front:
                shutHub()
                if givesPanel {
                    host.standAside(false)
                } else if isShown {
                    host.dismiss()
                }
            }
        }
    }

    func shutHub() {
        guard isHubOpen else { return }
        stopDragWait()
        hub.settlePane()
        saveColumns()
        hub.close()
        host.showHub(false)
        leave(motion: nil) {
            hubState = .closed
            closeHubData()
        }
        readHubAhead()
    }

    private func closeHubData() {
        hubStore?.dismissAsk()
        hubStore = nil
        if settingsBook.isOpen { settingsBook.closed() }
    }
}
