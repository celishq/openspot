import Foundation

extension SpotsModel {
    func takeHubItems() {
        guard isHubOpen else { return }
        let running = ownItems()
        let listed = Set(running.map(\.id))
        let yours = running + turnedOffItems { !listed.contains($0.id) }
        let settings = SettingsPage.Section.groups.map { $0.map(settingsItem) }
        hub.take(installed: yours, store: storeItems(yours: yours), pages: settings, stores: hubStore?.stores ?? [])
        if pressDepth == 0 { takePage() }
    }

    private func ownItems() -> [HubListItem] {
        let placed = Set(placedCards().map(\.id))
        let waiting = Dictionary(settingsBook.spots.waiting.map { ($0.id, $0.fix) }) { first, _ in first }
        let updates = Set(hubStore?.updates.map(\.id) ?? [])
        let mine = hubStore?.mine ?? [:]
        let removals = storeRemovals
        return entries
            .filter { $0.item == nil && isInHub($0.spot) }
            .sorted { $0.spot.comesBefore($1.spot) }
            .map { entry in
                let id = entry.id
                var own = HubOwnSpot(entry.spot)
                own.standing.place = placed.contains(id) ? .onPanel : arranges(entry) ? .offPanel : HubPlace(withoutCard: entry.spot)
                own.standing.hasUpdate = updates.contains(id)
                own.standing.fix = waiting[id] ?? nil
                own.needsPermission = waiting[id] != nil
                own.location = hubLocation(of: entry.spot)
                own.size = entry.size
                own.isRunning = entry.isActive
                own.canRemove = canRemove(id)
                own.picture = settingsBook.pictures[id]
                own.version = mine[id]?.version
                own.isEdited = mine[id]?.copy == .edited
                own.listing = mine[id]?.listing
                if mine[id]?.ownership == .yours {
                    own.inStore = own.listing.flatMap { storeWatch?.releases[$0] }.map { .released($0.version, $0.status) } ?? .notPublished
                    own.removalRight = own.listing.map(removals.own.contains) == true ? .owner : nil
                }
                return HubListItem(id: id, kind: .spot(own), title: entry.spot.name, line: entry.spot.subtitle ?? entry.state.subtitle ?? "", act: storeAct(on: id), search: Self.foundItem(entry).searchText)
            }
    }

    private func turnedOffItems(where isListed: (Spot) -> Bool) -> [HubListItem] {
        lastScan.spots
            .filter { $0.isOff && isListed($0) && isInHub($0) }
            .sorted { $0.comesBefore($1) }
            .map { spot in
                var own = HubOwnSpot(spot)
                own.standing.place = .turnedOff
                own.location = hubLocation(of: spot)
                own.picture = settingsBook.pictures[spot.id]
                return HubListItem(id: spot.id, kind: .spot(own), title: spot.name, line: spot.subtitle ?? "")
            }
    }

    private func storeItems(yours: [HubListItem]) -> [HubListItem] {
        let had = Dictionary(yours.map { ($0.id, $0) }) { first, _ in first }
        let home = StoreSource.relay(files.defaultStore(in: config)).address
        let listedAtHome = Set(hubStore?.stores.first { $0.id == home }?.spots ?? [])
        let removals = storeRemovals
        return (hubStore?.offered ?? []).map { card in
            var offered = HubStoreSpot(card.spot)
            offered.isInstalled = card.copy != .missing
            if offered.isInstalled, let standing = had[card.id]?.standing { offered.standing = standing }
            offered.level = SpotReach(spot: card.spot).level
            offered.published = card.published
            offered.listing = card.listing
            offered.removalRight = listedAtHome.contains(card.id) ? card.listing.flatMap(removals.right) : nil
            return HubListItem(id: card.id, kind: .store(offered), title: card.spot.name, line: card.spot.subtitle ?? "", act: storeAct(on: card.id))
        }
    }

    private var storeRemovals: StoreRemovals {
        storeWatch?.removals ?? StoreRemovals()
    }

    private func isInHub(_ spot: Spot) -> Bool {
        switch origin(of: spot) {
        case .mine, .core: true
        case .builtIn: spot.isOfApp && spot.isListedInHub
        case .store, nil: false
        }
    }

    private func hubLocation(of spot: Spot) -> HubLocation {
        origin(of: spot) == .mine ? .yours : .openspot
    }

    static func item(of section: SettingsPage.Section) -> String {
        "openspot:\(section.rawValue)"
    }

    private func settingsItem(_ section: SettingsPage.Section) -> HubListItem {
        guard section == .account else { return HubListItem(id: Self.item(of: section), kind: .page(section), title: section.title, line: section.summary) }
        let account = settingsBook.account?.signedIn == true ? settingsBook.account : nil
        let handle = account?.handle.map { AccountHandle($0)?.name ?? $0 }
        return HubListItem(id: Self.item(of: section), kind: .page(section), title: account == nil ? "Sign In" : handle.map { "@\($0)" } ?? "Signed In", line: section.summary)
    }
}
