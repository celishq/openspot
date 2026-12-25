import Foundation

extension SpotsModel {
    public func openPage(ofSpot id: String) {
        asOnePress {
            guard hasSpot(id) else { return }
            openHub()
            guard isHubOpen else { return }
            hub.session.hasListFocus = false
            hub.open(picking: id)
        }
    }

    func hasSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil }
    }

    public func takeOffer() {
        asOnePress {
            guard let item = hub.pageItem else { return }
            switch item.offer {
            case .get: getPage()
            case .update:
                guard let store = hubStore else { return }
                Task { await store.update(item.id) }
            case .allow: fix(item.id)
            case .approve: approveProposal()
            case .publish:
                guard let store = hubStore, item.act == nil else { return }
                let account = account
                Task { await store.publish(item.id, by: account) }
            case .openInSpots: openPage(ofSpot: item.id)
            case .judged, nil: break
            }
        }
    }

    public func openNewSpot() {
        asOnePress {
            _ = open(Self.newSpot)
        }
    }

    static let newSpot = "openspot/new"

    func takePage() {
        if hub.isPageStale, hub.opening == nil { showPage() }
    }

    private func showPage() {
        hub.isPageStale = false
        settingsBook.turn(from: hub.loadedPage, to: hub.page)
        hub.loadedPage = hub.page
        defer { takePanePreview() }
        HubMeter.meter?.pageLoads += 1
        guard isHubOpen else { return }
        guard let item = hub.pageItem else { return }
        if placement(of: item.id) != nil { select(item.id) } else if item.place == .offPanel { cardPick = .nothing }
        switch item.kind {
        case .page, .setting: break
        case .spot:
            settingsBook.readSettingItems(of: item.id)
            showInstalledPage(item.id)
        case .store: showStorePage(item.id)
        }
    }

    private func showInstalledPage(_ id: String) {
        guard let store = hubStore, store.installedPage?.id != id else { return }
        Task { await store.showInstalledPage(id) }
    }

    private func showStorePage(_ id: String) {
        guard let store = hubStore, store.page?.id != id, !store.showKept(id) else { return }
        Task { _ = await store.show(id, search: nil) }
    }
}
