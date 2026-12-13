import Foundation
import Observation

@MainActor
@Observable
public final class Store {
    public private(set) var sources: [StoreSource] = []
    private(set) var states: [StoreSource: StoreState] = [:]
    public private(set) var stores: [StoreShelf] = []
    public private(set) var isRead = false
    public private(set) var place = StorePlace.mine
    public private(set) var query = ""
    public private(set) var cards: [StoreCard] = []
    public private(set) var offered: [StoreCard] = []
    public private(set) var updates: [StoreCard] = []
    public private(set) var mine: [String: StoreCard] = [:]
    public private(set) var samples: [String: SpotSamples] = [:]
    public private(set) var page: StorePage? {
        didSet {
            guard page == nil else { return }
            if shown != nil { shown = nil }
        }
    }
    public private(set) var ask: StoreAsk?
    public private(set) var about: StorePage?
    @ObservationIgnored private var aboutOpening: String?
    public private(set) var shown: SampleChoice?
    public private(set) var fetching: Set<String> = []
    public private(set) var proposal: StoreProposalPage?
    public internal(set) var running: Set<String> = []
    @ObservationIgnored private var shelves: [StorePlace: SearchList<StoreCard>] = [:]
    @ObservationIgnored private var orders: [StorePlace: [String]] = [:]
    @ObservationIgnored private var opening: String?
    @ObservationIgnored private var wanted: String?
    @ObservationIgnored private var pages: [String: (card: StoreCard, page: StorePage)] = [:]
    @ObservationIgnored private var readingAhead: Task<Void, Never>?
    @ObservationIgnored private var opened: StoreSource?
    @ObservationIgnored private var checking: Task<Void, Never>?
    @ObservationIgnored private var marks = StoreMarks()
    @ObservationIgnored private var readsStarted = 0
    @ObservationIgnored private var newestRead = 0
    @ObservationIgnored private var hearing: Task<Void, Never>?
    @ObservationIgnored private var offers: [String: String] = [:]
    @ObservationIgnored private(set) var reads = 0
    @ObservationIgnored let places: AppPlaces
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private let tools: SwiftBuild
    @ObservationIgnored private let changed: @MainActor () async -> Void
    @ObservationIgnored private let installed: @MainActor (String, PanelCell?) async -> [String]
    @ObservationIgnored private var clashCell: PanelCell?
    @ObservationIgnored let toast: @MainActor (ToastNote) -> Void
    @ObservationIgnored let listed: @MainActor () -> Void

    public init(
        places: AppPlaces, clock: RunClock = RunClock(), tools: URL = URL(fileURLWithPath: "/usr/bin", isDirectory: true), changed: @escaping @MainActor () async -> Void = {},
        installed: @escaping @MainActor (String, PanelCell?) async -> [String] = { _, _ in [] }, toast: @escaping @MainActor (ToastNote) -> Void = { _ in },
        listed: @escaping @MainActor () -> Void = {}
    ) {
        self.places = places
        self.clock = clock
        self.tools = SwiftBuild(tools: tools)
        self.changed = changed
        self.installed = installed
        self.toast = toast
        self.listed = listed
        hearing = Task { [weak self, ends = places.relayCopies.ends()] in
            for await _ in ends {
                guard let self else { return }
                await self.readIfChanged()
            }
        }
    }

    isolated deinit {
        hearing?.cancel()
    }

    public var isFetchingPage: Bool {
        page.map { $0.isCard && fetching.contains($0.id) } ?? false
    }

    public var isSettled: Bool {
        isRead && (page != nil || offered.isEmpty)
    }

    public func state(of source: StoreSource) -> StoreState {
        states[source] ?? .ready
    }

    public var placesInOrder: [StorePlace] {
        [.mine] + sources.map { .source($0) }
    }

    public func read() async {
        await read(checking: true)
    }

    func readKept() async {
        await read(checking: false)
    }

    private func read(checking: Bool) async {
        if checking { check() }
        readsStarted += 1
        let started = readsStarted
        let shelf = await Self.read(places, opened: opened, orders: orders, now: clock.now())
        if shelf.tookUpdates { await changed() }
        guard started > newestRead else { return }
        newestRead = started
        let pageCard = page.flatMap { home(of: $0.id)?.card }
        let aboutCard = about.flatMap { about in shelves[.mine]?.all.first { $0.id == about.id } }
        reads += 1
        if sources != shelf.sources { sources = shelf.sources }
        if states != shelf.states { states = shelf.states }
        marks = shelf.marks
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
        if let id = aboutOpening { await showAbout(id) } else if let about, shelves[.mine]?.all.first(where: { $0.id == about.id }) != aboutCard { await showAbout(about.id) }
    }

    private func readIfChanged() async {
        if await Self.readMarks(places) != marks { await read(checking: false) }
    }

    public func showAbout(_ id: String) async {
        aboutOpening = id
        let next = await StorePlace.mine.readPage(id, in: places, opened: nil, tools: tools, now: clock.now())
        guard aboutOpening == id else { return }
        aboutOpening = nil
        if next != about { about = next }
    }

    func check() {
        guard checking == nil else { return }
        let places = places
        let now = clock.now()
        checking = Task { [weak self] in
            await places.refreshStores(now: now, within: RelayCopy.checkOnOpen)
            self?.checking = nil
        }
    }

    public func show(_ id: String?, search text: String?) async -> Bool {
        if let id { wanted = id }
        if id.flatMap(home(of:)) == nil || text != nil { await read() }
        if let id, wanted != id { return false }
        if let text {
            query = text
            move(to: places(matching: SearchQuery(text: text)).first ?? .mine)
            match()
        }
        guard let id else {
            if text == nil { openHome() }
            return true
        }
        guard let found = placesInOrder.first(where: { place in shelves[place]?.all.contains { $0.id == id } == true }) else { return false }
        if page?.id == id, place == found { return true }
        move(to: found)
        await load(id)
        return page?.id == id
    }

    func openHome() {
        guard wanted == nil, place == .mine, page == nil, let home = sources.first(where: { $0.relay != nil }) else { return }
        move(to: .source(home))
    }

    public func show(source text: String) async -> Bool {
        let stores = places.config.keptStores
        let fetch = places.fetch
        let isLink = StoreSource.namesImport(text)
        switch await Self.run({ isLink ? try await StoreSource.read(import: text, keptIn: stores, fetch: fetch) : try StoreSource(opening: URL(fileURLWithPath: text)) }) {
        case .failure(let error):
            toast(.failure("Openspot cannot open \(isLink ? text : URL(fileURLWithPath: text).lastPathComponent). \(SpotsModel.reason(error))"))
            return false
        case .success(let source):
            return await show(opened: source)
        }
    }

    public func show(proposal next: StoreProposal) async -> Bool {
        switch await Self.run({ try StoreSource(file: next.file) }) {
        case .failure(let error):
            toast(.failure("Openspot cannot open the release. \(SpotsModel.reason(error))"))
            return false
        case .success(let source):
            guard await show(opened: source), let id = page?.id else { return false }
            proposal = StoreProposalPage(event: next.event, item: id, source: source)
            listed()
            return true
        }
    }

    func judge(_ verdict: StoreVerdict, reason: String, by account: Account) async -> String? {
        guard let shown = proposal, !running.contains(shown.item), let network = places.network else { return nil }
        let moderation = StoreModeration(store: places.defaultStore(in: places.config.read()), network: network, account: account)
        running.insert(shown.item)
        listed()
        let result = await Self.run { try await moderation.judge(shown.event, verdict, reason: reason) }
        running.remove(shown.item)
        switch result {
        case .success(let said):
            if proposal == shown { proposal = nil }
            listed()
            let line = said.trimmingCharacters(in: .newlines)
            toast("\(line)")
            return line
        case .failure(let error):
            listed()
            toast(.failure(SpotsModel.reason(error)))
            return nil
        }
    }

    private func show(opened source: StoreSource) async -> Bool {
        if proposal?.source != source { proposal = nil }
        opened = source
        await read()
        guard let id = shelves[.source(source)]?.all.first?.id else { return false }
        query = ""
        move(to: .source(source))
        match()
        await load(id)
        return page?.id == id
    }

    public func choose(_ next: StorePlace) {
        move(to: next)
    }

    func move(to next: StorePlace) {
        opening = nil
        if page != nil { page = nil }
        guard next != place else { return }
        place = next
        match()
    }

    public func search(_ text: String) {
        guard text != query else { return }
        query = text
        if page != nil { page = nil }
        match()
    }

    public func open(_ id: String) async {
        wanted = id
        await load(id)
    }

    @discardableResult
    public func showKept(_ id: String) -> Bool {
        wanted = id
        guard let kept = pages[id], !kept.page.isCard, let home = home(of: id), home.card == kept.card else { return false }
        move(to: home.place)
        page = kept.page
        show(kept.page.samples.first)
        return true
    }

    func kept(_ id: String) -> StorePage? {
        pages[id]?.page
    }

    private func home(of id: String) -> (place: StorePlace, card: StoreCard)? {
        for place in placesInOrder {
            if let card = shelves[place]?.all.first(where: { $0.id == id }) { return (place, card) }
        }
        return nil
    }

    private func readAhead() {
        guard readingAhead == nil else { return }
        let due = offered.map(\.id).filter { pages[$0] == nil }
        guard !due.isEmpty else { return }
        readingAhead = Task { [weak self] in
            for id in due {
                guard let self, self.pages[id] == nil, let home = self.home(of: id) else { continue }
                let next = await home.place.readPage(id, in: self.places, opened: self.opened, tools: self.tools, now: self.clock.now())
                if let next, self.home(of: id)?.card == home.card { self.pages[id] = (home.card, next) }
            }
            self?.readingAhead = nil
        }
    }

    func load(_ id: String) async {
        opening = id
        let next = await place.readPage(id, in: places, opened: opened, tools: tools, now: clock.now())
        guard opening == id else { return }
        opening = nil
        if let next, let home = home(of: id), home.place == place { pages[id] = (home.card, next) }
        guard wanted == nil || wanted == id else { return }
        let choice = page?.id == next?.id ? next?.samples.kept(shown) : next?.samples.first
        if next?.isCard == true { fetch(id) }
        if next != page { page = next }
        show(choice)
        for author in next?.authors ?? [] { Task.detached(priority: .utility) { [places] in await places.refreshHandle(of: author.account, handle: author.handle) } }
    }

    public func fetch(_ id: String) {
        guard !fetching.contains(id), let relay = home(of: id)?.place.source?.relay else { return }
        fetching.insert(id)
        let places = places
        Task { [weak self] in
            _ = await Self.run({ try await places.getStoreSpot(id, in: relay) })
            guard let self else { return }
            self.pages[id] = nil
            if self.page?.id == id { await self.load(id) }
            self.fetching.remove(id)
        }
    }

    public func show(size: SampleSize) {
        guard let samples = page?.samples, let shown, let sample = samples.sample(shown.sample) else { return }
        show(samples.choice(of: sample, keeping: size))
    }

    public func show(sample id: String) {
        guard let samples = page?.samples, let sample = samples.sample(id) else { return }
        show(samples.choice(of: sample, keeping: shown?.size ?? .card(samples.size)))
    }

    private func show(_ choice: SampleChoice?) {
        if choice != shown { shown = choice }
    }

    public func installPage(at cell: PanelCell? = nil) async {
        guard let page, !fetching.contains(page.id) else { return }
        let id = page.id
        if page.isCard {
            let places = places
            let store = place.source?.relay
            if case .failure(let error) = await Self.run({ try await places.getStoreSpot(id, in: store) }) {
                toast(.failure("Openspot did not get \(page.spot.name). \(SpotsModel.reason(error))"))
                return
            }
            await load(id)
            toast("Openspot fetched \(page.spot.name) and checked each file. Read its review, then choose Get again.")
            return
        }
        switch await Self.review(id, at: place, places, opened: opened, tools: tools, now: clock.now()) {
        case .success(let review?) where review.lines != page.trust:
            await load(id)
            toast("\(review.name) changed after you opened its page, so Openspot added nothing. Read it again.")
        case .success(let review?) where review.clashes:
            clashCell = cell
            ask = .clash(review)
        case .success(let review?):
            await act(landing: review.install.landing(nil), at: cell) { try await review.install.run(nil, isConfirmed: true) }
        case .success(nil): toast("\(id) is one of your spots already.")
        case .failure(let error): toast(.failure(SpotsModel.reason(error)))
        }
    }

    public func update(_ id: String) async {
        let update = SpotUpdate(places: places, clock: clock)
        if case .failure(let error) = await Self.run({ try await update.fetch(id) }) {
            toast(.failure("Openspot did not update \((try? update.name(of: id)) ?? id). \(SpotsModel.reason(error))"))
            await read()
            return
        }
        await ask(id, as: StoreAsk.update)
    }

    public func update(_ ids: [String]) async {
        let update = SpotUpdate(places: places, clock: clock)
        let seen = offers
        _ = await act {
            var said = ""
            for id in ids { said += try await update.run(id, isConfirmed: false, seen: seen) }
            return said
        }
    }

    public func updateAll() async {
        let update = SpotUpdate(places: places, clock: clock)
        let seen = offers
        _ = await act { try await update.run(nil, isConfirmed: false, seen: seen) }
    }

    public func revert(_ id: String) async {
        await ask(id, as: StoreAsk.revert)
    }

    private func ask(_ id: String, as make: (StoreChange) -> StoreAsk) async {
        let update = SpotUpdate(places: places, clock: clock)
        switch await Self.run({ try StoreChange(id: id, name: update.name(of: id), powers: update.powers(id), reviewed: update.readSourceHash(id)) }) {
        case .success(let change): ask = make(change)
        case .failure(let error): toast(.failure(SpotsModel.reason(error)))
        }
    }

    public func confirm(_ clash: SpotClash? = nil) async {
        guard let ask else { return }
        let update = SpotUpdate(places: places, clock: clock)
        switch ask {
        case .clash(let review):
            guard let clash else { return }
            self.ask = nil
            await act(landing: review.install.landing(clash), at: clashCell) { try await review.install.run(clash, isConfirmed: true) }
        case .update(let change):
            self.ask = nil
            if !(await act { try await update.run(change.id, isConfirmed: true, reviewed: change.reviewed) }) { await read() }
        case .revert(let change):
            self.ask = nil
            await act { try await update.revert(change.id, isConfirmed: true, reviewed: change.reviewed) }
        }
    }

    public func dismissAsk() {
        if ask != nil { ask = nil }
    }

    @discardableResult
    private func act(landing id: String? = nil, at cell: PanelCell? = nil, _ work: @escaping @Sendable () async throws -> String) async -> Bool {
        switch await Self.run(work) {
        case .success(let said):
            await changed()
            let off = if let id { await installed(id, cell) } else { [String]() }
            await read()
            let moved = off.isEmpty ? "" : " Moved \(off.joined(separator: ", ")) off the panel."
            toast(ToastNote(words: said.trimmingCharacters(in: .newlines) + moved))
            return true
        case .failure(let error):
            toast(.failure(SpotsModel.reason(error)))
            return false
        }
    }

    private func list() {
        var seen = Set<String>()
        let nextOffered = placesInOrder.dropFirst().flatMap { shelves[$0]?.all ?? [] }.filter { seen.insert($0.id).inserted }
        let nextUpdates = shelves[.mine]?.all.filter { $0.mark == .update } ?? []
        if nextOffered != offered { offered = nextOffered }
        if nextUpdates != updates { updates = nextUpdates }
        let nextMine = Dictionary((shelves[.mine]?.all ?? []).map { ($0.id, $0) }) { first, _ in first }
        if nextMine != mine { mine = nextMine }
        let nextSamples = Dictionary(nextOffered.map { ($0.id, $0.samples) }) { first, _ in first }
        if nextSamples != samples { samples = nextSamples }
        var taken = Set<String>()
        let nextStores = sources.map { source in
            StoreShelf(
                id: source.address, name: source.name, isRelay: source.relay != nil, state: state(of: source),
                spots: (shelves[.source(source)]?.all ?? []).map(\.id).filter { taken.insert($0).inserted }
            )
        }
        if nextStores != stores { stores = nextStores }
        listed()
    }

    private func match() {
        let search = SearchQuery(text: query)
        let next = shelves[place]?.matching(search) ?? []
        if next != cards { cards = next }
    }

    private func places(matching search: SearchQuery) -> [StorePlace] {
        (placesInOrder.dropFirst() + [.mine]).filter { shelves[$0]?.matching(search).isEmpty == false }
    }

    @concurrent
    nonisolated static func run<T: Sendable>(_ work: @Sendable () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await work()) } catch { return .failure(error) }
    }

    @concurrent
    private nonisolated static func readMarks(_ places: AppPlaces) async -> StoreMarks {
        places.readStoreMarks()
    }

    nonisolated static func sources(in places: AppPlaces, config: Config, opened: StoreSource?) -> [StoreSource] {
        places.foundStores(in: config) + [opened].compactMap { $0 }
    }

    @concurrent
    private nonisolated static func read(_ places: AppPlaces, opened: StoreSource?, orders: [StorePlace: [String]], now: Date) async -> StoreRead {
        let update = SpotUpdate(places: places)
        let tookUpdates = await update.takeEachWithNoNewPower()
        let config = places.config.read()
        let sources = sources(in: places, config: config, opened: opened)
        let account = (try? places.account.record())?.account
        let mine = SpotCatalog(places: places, config: config, stores: []).read().filter(\.isAdded).map { item in
            let proof = places.readProof(of: item.spot)
            var card = card(id: item.id, spot: item.spot, mark: StoreMark(of: item), proof: proof, updated: item.revision?.day(now: now), in: places)
            card.ownership = SpotOwnership.read(item.spot, proof: proof, account: account, in: places.spots)
            return card
        }
        let had = Set(mine.map(\.id))
        var cards: [StorePlace: [StoreCard]] = [.mine: mine]
        for source in sources {
            cards[.source(source)] = ordered(source.spots().compactMap { file in
                file.spots.first.map { spot in
                    let proof = places.readProof(of: spot)
                    let published = proof.map { Date(timeIntervalSince1970: TimeInterval($0.last.event.createdAt)) }
                    return card(id: file.id, spot: spot, mark: had.contains(file.id) ? .installed : nil, proof: proof, updated: published.map { SpotRevision(date: $0, hash: "").day(now: now) }, published: published, in: places)
                }
            }, kept: orders[.source(source)])
        }
        let relays = sources.compactMap(\.relay)
        let copies = Dictionary(relays.compactMap { relay in relay.copy.read().map { (relay, $0) } }) { first, _ in first }
        let marks = StoreMarks(
            stamps: copies.mapValues(\.checked), failures: Dictionary(relays.compactMap { relay in places.relayCopies.failure(of: relay.copy).map { (relay, $0) } }) { first, _ in first }
        )
        let states = sources.map { source in
            (source, source.state(copy: source.relay.flatMap { copies[$0] }, failure: source.relay.flatMap { marks.failures[$0] }, hasSpots: cards[.source(source)]?.isEmpty == false))
        }
        return StoreRead(
            sources: sources, states: Dictionary(states.filter { $0.1 != .ready }) { first, _ in first }, marks: marks, shelves: cards.mapValues { SearchList($0) { $0.readSearchText() } },
            tookUpdates: tookUpdates, offers: update.readOffers()
        )
    }

    private nonisolated static func card(id: String, spot: Spot, mark: StoreMark?, proof: SpotProof?, updated: String?, published: Date? = nil, in places: AppPlaces) -> StoreCard {
        StoreCard(id: id, spot: spot, mark: mark, author: proof.map { places.readAuthor(account: $0.author.account, handle: $0.author.handle).name }, version: proof?.version, updated: updated, published: published)
    }

    private nonisolated static func ordered(_ cards: [StoreCard], kept: [String]?) -> [StoreCard] {
        let sorted = cards.sorted { $0.spot.comesBefore($1.spot) }
        guard let kept else { return sorted.filter { $0.mark == nil } + sorted.filter { $0.mark != nil } }
        let rank = Dictionary(kept.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return sorted.filter { rank[$0.id] != nil }.sorted { rank[$0.id, default: 0] < rank[$1.id, default: 0] } + sorted.filter { rank[$0.id] == nil }
    }

    @concurrent
    private nonisolated static func review(_ id: String, at place: StorePlace, _ places: AppPlaces, opened: StoreSource?, tools: SwiftBuild, now: Date) async -> Result<StoreReview?, Error> {
        let lacksTools = !(await tools.hasTools())
        return Result {
            let config = places.config.read()
            let sources = sources(in: places, config: config, opened: opened)
            let chosen = place.source.flatMap { place in sources.first { $0 == place } }
            guard let install = try SpotCatalog(places: places, config: config, stores: sources).install(id, in: places, from: chosen) else { return nil }
            let source = chosen ?? sources.first { $0.find(id) != nil }
            return StoreReview(
                name: install.name, from: "From \(source?.name ?? install.source.deletingLastPathComponent().lastPathComponent)",
                updated: (try? SpotRevision(of: install.source))?.updatedLine(now: now), lines: try install.review(lacksTools: lacksTools).lines, install: install,
                clashes: install.clashes()
            )
        }
    }
}
