import Foundation

extension Store {
    public func read() async {
        await read(checking: true)
    }

    func readKept() async {
        await read(checking: false)
    }

    func read(checking: Bool) async {
        if checking { check() }
        readsStarted += 1
        let started = readsStarted
        let shelf = await Self.read(places, opened: opened, orders: orders, now: clock.now())
        if shelf.tookUpdates { await changed() }
        guard started > newestRead else { return }
        newestRead = started
        let pageCard = page.flatMap { home(of: $0.id)?.card }
        let installedPageCard = installedPage.flatMap { mineCard($0.id) }
        reads += 1
        if sources != shelf.sources { sources = shelf.sources }
        if states != shelf.states { states = shelf.states }
        copies = shelf.copies
        shelves = shelf.shelves
        offers = shelf.offers
        orders = shelves.filter { $0.key != .mine }.mapValues { $0.all.map(\.id) }
        if shelves[place] == nil {
            place = .mine
            page = nil
        }
        match()
        list()
        if !isRead { isRead = true }
        pages = pages.filter { id, kept in home(of: id)?.card == kept.card }
        readAhead()
        if let id = page?.id, opening == nil, home(of: id)?.card != pageCard { await load(id) }
        if let id = installedPageOpening { await showInstalledPage(id) } else if let installedPage, mineCard(installedPage.id) != installedPageCard { await showInstalledPage(installedPage.id) }
    }

    func readIfChanged() async {
        if await Self.readCopies(places) != copies { await read(checking: false) }
    }

    func check() {
        guard checking == nil else { return }
        let places = places
        let now = clock.now()
        checking = Task { [weak self] in
            await places.refreshStores(now: now, within: RelayStore.checkOnOpen)
            self?.checking = nil
        }
    }

    @concurrent
    nonisolated static func readCopies(_ places: AppPlaces) async -> [RelayStore: RelayCopyState] {
        places.readCopyStates(in: places.config.read())
    }

    @concurrent
    nonisolated static func read(_ places: AppPlaces, opened: StoreSource?, orders: [StorePlace: [String]], now: Date) async -> StoreRead {
        let yours = InstalledSpots(places: places)
        let tookUpdates = await yours.takeEachWithNoNewPower()
        let config = places.config.read()
        let sources = sources(in: places, config: config, opened: opened)
        let account = (try? places.account.record())?.account
        let own = SpotCatalog(places: places, config: config, stores: []).read().filter(\.isAdded)
        let mine = own.map { item in
            let proof = places.readProof(of: item.spot)
            var card = card(id: item.id, spot: item.spot, copy: item.copy, proof: proof, updated: item.revision?.day(now: now), in: places)
            card.ownership = SpotOwnership.read(item.spot, proof: proof, account: account, in: places.spots)
            if card.ownership == .yours, let account { card.listing = places.readListing(of: item.spot, by: account, signed: proof) }
            return card
        }
        let had = Dictionary(own.map { ($0.id, $0) }) { first, _ in first }
        var cards: [StorePlace: [StoreCard]] = [.mine: mine]
        for source in sources {
            cards[.source(source)] = ordered(source.spots().compactMap { file in
                file.spots.first.map { spot in
                    let proof = places.readProof(of: spot)
                    let published = proof.map { Date(timeIntervalSince1970: TimeInterval($0.last.event.createdAt)) }
                    return card(id: file.id, spot: spot, copy: places.readCopy(of: spot, in: source, as: had[file.id]), proof: proof, updated: published?.day(now: now), published: published, drawsViews: false, in: places)
                }
            }, kept: orders[.source(source)])
        }
        let copies = places.readCopyStates(in: config)
        let states = sources.map { source in (source, source.state(of: source.relay.flatMap { copies[$0] }, hasSpots: cards[.source(source)]?.isEmpty == false)) }
        return StoreRead(
            sources: sources, states: Dictionary(states.filter { $0.1 != .ready }) { first, _ in first }, copies: copies, shelves: cards.mapValues { SearchList($0) { $0.readSearchText() } },
            tookUpdates: tookUpdates, offers: yours.readOffers()
        )
    }

    nonisolated static func card(id: String, spot: Spot, copy: SpotCopy, proof: SpotProof?, updated: String?, published: Date? = nil, drawsViews: Bool = true, in places: AppPlaces) -> StoreCard {
        StoreCard(id: id, spot: spot, copy: copy, author: proof.map { places.readAuthor(account: $0.author.account, handle: $0.author.handle).name }, version: proof?.version, updated: updated, published: published, listing: proof.map { SpotListing($0) }, drawsViews: drawsViews)
    }

    nonisolated static func ordered(_ cards: [StoreCard], kept: [String]?) -> [StoreCard] {
        let sorted = cards.sorted { $0.spot.comesBefore($1.spot) }
        guard let kept else { return sorted.filter { $0.copy == .missing } + sorted.filter { $0.copy != .missing } }
        let rank = Dictionary(kept.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return sorted.filter { rank[$0.id] != nil }.sorted { rank[$0.id, default: 0] < rank[$1.id, default: 0] } + sorted.filter { rank[$0.id] == nil }
    }

    func mineCard(_ id: String) -> StoreCard? {
        shelves[.mine]?.all.first { $0.id == id }
    }
}
