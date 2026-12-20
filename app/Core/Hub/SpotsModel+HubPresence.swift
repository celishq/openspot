import Foundation

extension SpotsModel {
    public func arrange(at tab: HubTab = .spots) {
        asOnePress {
            if isPanelOverHub {
                returnToHub()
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
        frontAtEnd = .hub
    }

    @discardableResult
    public func raisePanel() -> Bool {
        asOnePress {
            guard isHubOpen else { return false }
            leaveMenu()
            stopDragWait()
            hub.settlePane()
            saveColumns()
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
            selection = .card(0)
            forgetArrangements()
            updateVisible()
        }
        takePanePreview()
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
        hub.settlePane()
        saveColumns()
        hub.close()
        host.closeHubWindow()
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
