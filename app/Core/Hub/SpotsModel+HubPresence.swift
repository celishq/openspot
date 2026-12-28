import Foundation

extension SpotsModel {
    public func openHub(at tab: HubTab = .spots) {
        asOnePress {
            if isPanelOverHub {
                returnToHub()
                show(tab: tab)
                return
            }
            guard !isHubOpen else { return }
            if openSheetID != nil { closeSheet(moving: false) }
            showWindow()
            if !hub.pane.isPlaced { readColumns() }
            openHubStore()
            enterArrange(motion: nil) { hubState = .front }
            loadHub(at: tab)
            endAttachmentOpening()
            frontAtEnd = .hub
        }
    }

    public func reopenHub(at tab: HubTab?) {
        openHub(at: tab ?? hub.tab)
    }

    @discardableResult
    public func raisePanel() -> Bool {
        asOnePress {
            guard isHubOpen else { return false }
            panelOpener = .person
            leaveMenu()
            stopDragWait()
            keepHubColumns()
            leave(motion: nil) {
                hubState = .underPanel
                isShown = false
            }
            frontAtEnd = .panel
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
            query = ""
            cardPick = .first
            forgetArrangements()
            updateVisible()
        }
        takePanePreview()
        endAttachmentOpening()
        frontAtEnd = .hub
    }

    public func closeHub(givesPanel: Bool = false) {
        asOnePress {
            switch hubState {
            case .closed:
                return
            case .underPanel:
                hubState = .closed
                hub.close()
                host.closeHubWindow()
                closeHubData()
                readHubAhead()
            case .front:
                shutHub()
                if givesPanel {
                    frontAtEnd = .panel
                } else if isShown {
                    host.dismiss()
                }
            }
        }
    }

    func shutHub() {
        guard isHubOpen else { return }
        stopDragWait()
        keepHubColumns()
        hub.close()
        host.closeHubWindow()
        leave(motion: nil) {
            hubState = .closed
            closeHubData()
        }
        readHubAhead()
    }

    private func keepHubColumns() {
        hub.pane.settle()
        saveColumns()
    }

    private func closeHubData() {
        hubStore?.dismissAsk()
        hubStore = nil
        if settingsBook.isOpen { settingsBook.closed() }
    }

    func loadHub(at tab: HubTab) {
        if !settingsBook.isOpen { settingsBook.open(at: nil) }
        takeHubItems()
        hub.reopen(in: HubSession(clock: runs.clock), at: tab)
        hub.forgetTrail()
    }
}
