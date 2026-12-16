import Foundation
import Observation

@MainActor
@Observable
public final class Store {
    public internal(set) var sources: [StoreSource] = []
    var states: [StoreSource: StoreState] = [:]
    public private(set) var stores: [StoreShelf] = []
    public internal(set) var isRead = false
    public internal(set) var place = StorePlace.mine
    public private(set) var query = ""
    public private(set) var cards: [StoreCard] = []
    public private(set) var offered: [StoreCard] = []
    public private(set) var updates: [StoreCard] = []
    public private(set) var mine: [String: StoreCard] = [:]
    public private(set) var samples: [String: SpotSamples] = [:]
    public internal(set) var page: StorePage? {
        didSet {
            guard page == nil else { return }
            if shown != nil { shown = nil }
        }
    }
    public private(set) var ask: StoreAsk?
    public internal(set) var about: StorePage?
    @ObservationIgnored var aboutOpening: String?
    public private(set) var shown: SampleChoice?
    public private(set) var fetching: Set<String> = []
    public private(set) var proposal: StoreProposalPage?
    public internal(set) var running: Set<String> = []
    @ObservationIgnored var shelves: [StorePlace: SearchList<StoreCard>] = [:]
    @ObservationIgnored var orders: [StorePlace: [String]] = [:]
    @ObservationIgnored var opening: String?
    @ObservationIgnored private var wanted: String?
    @ObservationIgnored var pages: [String: (card: StoreCard, page: StorePage)] = [:]
    @ObservationIgnored private var fetches: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var readingAhead: Task<Void, Never>?
    @ObservationIgnored var opened: StoreSource?
    @ObservationIgnored var checking: Task<Void, Never>?
    @ObservationIgnored var copies: [RelayStore: RelayCopyState] = [:]
    @ObservationIgnored var readsStarted = 0
    @ObservationIgnored var newestRead = 0
    @ObservationIgnored private var hearing: Task<Void, Never>?
    @ObservationIgnored var offers: [String: String] = [:]
    @ObservationIgnored var reads = 0
    @ObservationIgnored let places: AppPlaces
    @ObservationIgnored let clock: RunClock
    @ObservationIgnored private let tools: SwiftBuild
    @ObservationIgnored let changed: @MainActor () async -> Void
    @ObservationIgnored private let installed: @MainActor (String, PanelCell?) async -> [String]
    @ObservationIgnored private var askCell: PanelCell?
    @ObservationIgnored private var isAnswerDue = false
    @ObservationIgnored private var isDeclined = false
    @ObservationIgnored private var waiting: [CheckedContinuation<Void, Never>] = []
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

    public func showAbout(_ id: String) async {
        aboutOpening = id
        let next = await StorePlace.mine.readPage(id, in: places, opened: nil, tools: tools, now: clock.now())
        guard aboutOpening == id else { return }
        aboutOpening = nil
        if next != about { about = next }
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
        guard let found = home(of: id)?.place else { return false }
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
        wanted = id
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

    private var offering: [StoreSource] {
        sources.filter { $0 == opened } + sources.filter { $0 != opened }
    }

    private func holds(_ id: String, in source: StoreSource) -> Bool {
        shelves[.source(source)]?.all.contains { $0.id == id } == true
    }

    func kept(_ id: String) -> StorePage? {
        pages[id]?.page
    }

    func home(of id: String) -> (place: StorePlace, card: StoreCard)? {
        if let source = offering.first(where: { holds(id, in: $0) }), let card = shelves[.source(source)]?.all.first(where: { $0.id == id }), card.mark == nil {
            return (.source(source), card)
        }
        for place in placesInOrder {
            if let card = shelves[place]?.all.first(where: { $0.id == id }) { return (place, card) }
        }
        return nil
    }

    func readAhead() {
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
        for author in next?.history.authors ?? [] { Task.detached(priority: .utility) { [places] in await places.refreshHandle(of: author.account, handle: author.handle) } }
    }

    public func fetch(_ id: String) {
        guard !fetching.contains(id), let relay = home(of: id)?.place.source?.relay else { return }
        fetching.insert(id)
        let places = places
        fetches[id] = Task { [weak self] in
            _ = await Self.run({ try await places.getStoreSpot(id, in: relay) })
            guard let self else { return }
            self.fetches[id] = nil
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

    public func installPage() async {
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
        await install(id, from: place, read: page.trust)
    }

    func install(_ id: String, at cell: PanelCell) async -> Bool {
        if home(of: id) == nil { await read() }
        guard let home = home(of: id) else { return true }
        await fetches[id]?.value
        if let relay = home.place.source?.relay {
            let places = places
            if case .failure(let error) = await Self.run({ try await places.getStoreSpot(id, in: relay) }) {
                toast(.failure("Openspot did not get \(home.card.spot.name). \(SpotsModel.reason(error))"))
                return true
            }
        }
        let open = page.flatMap { $0.id == id && !$0.isCard ? $0 : nil }
        return await install(id, from: home.place, read: open?.trust, at: cell)
    }

    private func put(_ next: StoreAsk, at cell: PanelCell?) async -> Bool {
        while isAnswerDue { await answer() }
        isAnswerDue = true
        isDeclined = false
        askCell = cell
        ask = next
        guard cell != nil else { return true }
        await answer()
        return !isDeclined
    }

    private func answer() async {
        await withCheckedContinuation { waiting.append($0) }
    }

    private func settle(isDeclined declined: Bool = false) {
        guard isAnswerDue else { return }
        isAnswerDue = false
        isDeclined = declined
        let ended = waiting
        waiting = []
        ended.forEach { $0.resume() }
    }

    @discardableResult
    private func install(_ id: String, from place: StorePlace, read: [ReviewLine]?, at cell: PanelCell? = nil) async -> Bool {
        switch await Self.review(id, at: place, places, opened: opened, tools: tools, now: clock.now()) {
        case .success(let review?) where read != nil && review.lines != read:
            await load(id)
            toast("\(review.name) changed after you opened its page, so Openspot added nothing. Read it again.")
        case .success(let review?) where cell != nil && read == nil && review.isAsked:
            return await put(.install(review), at: cell)
        case .success(let review?) where review.clashes:
            return await put(.clash(review), at: cell)
        case .success(let review?):
            await act(landing: review.install.landing(nil), at: cell) { try await review.install.run(nil, isConfirmed: true) }
        case .success(nil): toast("\(id) is one of your spots already.")
        case .failure(let error): toast(.failure(SpotsModel.reason(error)))
        }
        return true
    }

    public func update(_ id: String) async {
        guard await fetch(id, "update") else { return }
        await ask(id, as: StoreAsk.update)
    }

    public func update(_ ids: [String]) async {
        let yours = InstalledSpots(places: places, clock: clock)
        let seen = offers
        _ = await act {
            var said = ""
            for id in ids { said += try await yours.update(id, isConfirmed: false, seen: seen) }
            return said
        }
    }

    public func updateAll() async {
        let yours = InstalledSpots(places: places, clock: clock)
        let seen = offers
        _ = await act { try await yours.update(nil, isConfirmed: false, seen: seen) }
    }

    public func revert(_ id: String) async {
        guard await fetch(id, "revert") else { return }
        await ask(id, as: StoreAsk.revert)
    }

    private func fetch(_ id: String, _ verb: String) async -> Bool {
        let yours = InstalledSpots(places: places, clock: clock)
        guard case .failure(let error) = await Self.run({ try await yours.fetch(id) }) else { return true }
        toast(.failure("Openspot did not \(verb) \((try? yours.name(of: id)) ?? id). \(SpotsModel.reason(error))"))
        await read()
        return false
    }

    private func ask(_ id: String, as make: (StoreChange) -> StoreAsk) async {
        let yours = InstalledSpots(places: places, clock: clock)
        switch await Self.run({ try StoreChange(id: id, name: yours.name(of: id), powers: yours.powers(id), reviewed: yours.readSourceHash(id)) }) {
        case .success(let change): ask = make(change)
        case .failure(let error): toast(.failure(SpotsModel.reason(error)))
        }
    }

    public func confirm(_ clash: SpotClash? = nil) async {
        guard let ask else { return }
        if case .install(let review) = ask { return await agree(to: review) }
        defer { settle() }
        let yours = InstalledSpots(places: places, clock: clock)
        switch ask {
        case .install: return
        case .clash(let review):
            guard let clash else { return }
            self.ask = nil
            await act(landing: review.install.landing(clash), at: askCell) { try await review.install.run(clash, isConfirmed: true) }
        case .update(let change):
            self.ask = nil
            if !(await act { try await yours.update(change.id, isConfirmed: true, reviewed: change.reviewed) }) { await read() }
        case .revert(let change):
            self.ask = nil
            await act { try await yours.revert(change.id, isConfirmed: true, reviewed: change.reviewed) }
        }
    }

    private func agree(to review: StoreReview) async {
        ask = nil
        guard let home = home(of: review.id) else { return settle() }
        switch await Self.review(review.id, at: home.place, places, opened: opened, tools: tools, now: clock.now()) {
        case .success(let next?) where !next.isSame(as: review):
            toast("\(next.name) changed after Openspot asked, so it added nothing. Read it again.")
            ask = .install(next)
        case .success(let next?) where next.clashes:
            ask = .clash(next)
        case .success(let next?):
            await act(landing: next.install.landing(nil), at: askCell) { try await next.install.run(nil, isConfirmed: true) }
            settle()
        case .success(nil):
            toast("\(review.name) is one of your spots already.")
            settle()
        case .failure(let error):
            toast(.failure(SpotsModel.reason(error)))
            settle()
        }
    }

    public func dismissAsk() {
        guard ask != nil else { return }
        ask = nil
        settle(isDeclined: true)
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

    func list() {
        var claimed: [String: StoreSource] = [:]
        for source in offering {
            for card in shelves[.source(source)]?.all ?? [] where claimed[card.id] == nil { claimed[card.id] = source }
        }
        var seen = Set<String>()
        let offers = sources.map { source in (source, (shelves[.source(source)]?.all ?? []).filter { claimed[$0.id] == source && seen.insert($0.id).inserted }) }
        let nextOffered = offers.flatMap(\.1)
        let nextUpdates = shelves[.mine]?.all.filter { $0.mark == .update } ?? []
        if nextOffered != offered { offered = nextOffered }
        if nextUpdates != updates { updates = nextUpdates }
        let nextMine = Dictionary((shelves[.mine]?.all ?? []).map { ($0.id, $0) }) { first, _ in first }
        if nextMine != mine { mine = nextMine }
        let nextSamples = Dictionary(nextOffered.map { ($0.id, $0.samples) }) { first, _ in first }
        if nextSamples != samples { samples = nextSamples }
        let nextStores = offers.map { source, cards in
            StoreShelf(
                id: source.address, name: source.name, isRelay: source.relay != nil, state: state(of: source),
                spots: cards.map(\.id)
            )
        }
        if nextStores != stores { stores = nextStores }
        listed()
    }

    func match() {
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

    nonisolated static func sources(in places: AppPlaces, config: Config, opened: StoreSource?) -> [StoreSource] {
        places.foundStores(in: config) + [opened].compactMap { $0 }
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
            let reviewed = try install.review(lacksTools: lacksTools)
            let author = reviewed.shared.proof.map { places.readAuthor(account: $0.author.account, handle: $0.author.handle).name }
            return StoreReview(
                name: install.name, from: "From \(source?.name ?? install.source.deletingLastPathComponent().lastPathComponent)",
                updated: (try? SpotRevision(of: install.source))?.updatedLine(now: now), lines: reviewed.lines, author: author,
                warnings: reviewed.warnings, isRisky: author == nil || reviewed.uses.contains(.fullAccess), install: install,
                clashes: install.clashes(),
                isByAnother: SpotCatalog(places: places, config: config, stores: []).readItem(id).map { !places.readsSameSigner($0.spot, as: reviewed.shared.proof) } ?? false
            )
        }
    }
}
