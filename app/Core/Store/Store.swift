import Foundation
import Observation

@MainActor
@Observable
public final class Store {
    public private(set) var sources: [StoreSource] = []
    private(set) var states: [StoreSource: StoreState] = [:]
    public private(set) var place = StorePlace.mine
    public private(set) var query = ""
    public private(set) var cards: [StoreCard] = []
    public private(set) var groups: [StoreGroup] = []
    public private(set) var summary = ""
    public private(set) var page: StorePage?
    public private(set) var ask: StoreAsk?
    public internal(set) var trail = PageTrail(StoreStop(place: .mine, spot: nil))
    @ObservationIgnored private var shelves: [StorePlace: SearchList<StoreCard>] = [:]
    @ObservationIgnored private var opening: String?
    @ObservationIgnored private var opened: StoreSource?
    @ObservationIgnored private var checking: Task<Void, Never>?
    @ObservationIgnored private let places: AppPlaces
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private let swift: SwiftProgram
    @ObservationIgnored private let changed: @MainActor () async -> Void
    @ObservationIgnored private let toast: @MainActor (ToastNote) -> Void

    public init(
        places: AppPlaces, clock: RunClock = RunClock(), swift: SwiftProgram = SwiftProgram(), changed: @escaping @MainActor () async -> Void = {},
        toast: @escaping @MainActor (ToastNote) -> Void = { _ in }
    ) {
        self.places = places
        self.clock = clock
        self.swift = swift
        self.changed = changed
        self.toast = toast
    }

    public func state(of source: StoreSource) -> StoreState {
        states[source] ?? .ready
    }

    public var placesInOrder: [StorePlace] {
        [.mine] + sources.map { .source($0) }
    }

    public func read() async {
        let shelf = await Self.read(places, opened: opened)
        if shelf.tookUpdates { await changed() }
        if sources != shelf.sources { sources = shelf.sources }
        if states != shelf.states { states = shelf.states }
        shelves = shelf.cards.mapValues { SearchList($0) { SearchText(title: $0.spot.name, subtitle: $0.spot.subtitle, keywords: $0.spot.keywords) } }
        if shelves[place] == nil {
            place = .mine
            page = nil
            trail.replace(stop)
        }
        trail.keep { shelves[$0.place] != nil }
        match()
        check()
    }

    private func check() {
        guard checking == nil, sources.contains(where: { $0.link != nil }) else { return }
        let places = places
        let now = clock.now()
        checking = Task { [weak self] in
            let changed = await places.refreshStores(now: now)
            self?.checking = nil
            if changed { await self?.read() }
        }
    }

    public func show(_ id: String?, search text: String?) async -> Bool {
        await read()
        defer { arrive() }
        if let text {
            query = text
            let query = SearchQuery(text: text)
            let matched = (placesInOrder.dropFirst() + [.mine]).first { shelves[$0]?.matching(query).isEmpty == false }
            move(to: matched ?? .mine)
            match()
        }
        guard let id else { return true }
        guard let found = placesInOrder.first(where: { place in shelves[place]?.all.contains { $0.id == id } == true }) else { return false }
        if page?.id == id, place == found { return true }
        move(to: found)
        await load(id)
        return page?.id == id
    }

    public func show(file url: URL) async -> Bool {
        switch await Self.run({ try StoreSource(file: url) }) {
        case .failure(let error):
            toast(.failure("Openspot cannot open \(url.lastPathComponent). \(SpotsModel.reason(error))"))
            return false
        case .success(let source):
            opened = source
            await read()
            guard let id = shelves[.source(source)]?.all.first?.id else { return false }
            query = ""
            move(to: .source(source))
            match()
            await load(id)
            arrive()
            return page?.id == id
        }
    }

    public func choose(_ next: StorePlace) {
        move(to: next)
        arrive()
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
        arrive()
    }

    public func open(_ id: String) async {
        await load(id)
        guard page?.id == id else { return }
        arrive()
    }

    func load(_ id: String) async {
        opening = id
        let next = await Self.page(id, at: place, places, opened: opened, swift: swift, now: clock.now())
        guard opening == id else { return }
        opening = nil
        page = next
    }

    public func closePage() {
        opening = nil
        if page != nil { page = nil }
        arrive()
    }

    public func install(_ id: String) async {
        await install(id, shown: nil)
    }

    public func installPage() async {
        guard let page else { return }
        await install(page.id, shown: page.trust)
    }

    private func install(_ id: String, shown: [ReviewLine]?) async {
        switch await Self.review(id, at: place, places, opened: opened, now: clock.now()) {
        case .success(let review?) where !review.clashes && review.lines == shown:
            await act { try await review.install.run(nil, isConfirmed: true) }
        case .success(let review?): ask = review.clashes ? .clash(review) : .install(review)
        case .success(nil): toast("\(id) is one of your spots already.")
        case .failure(let error): toast(.failure(SpotsModel.reason(error)))
        }
    }

    public func update(_ id: String) async {
        await ask(id, as: StoreAsk.update)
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
            self.ask = .install(review.choosing(clash))
        case .install(let review):
            self.ask = nil
            await act { try await review.install.run(review.clash, isConfirmed: true) }
        case .update(let change):
            self.ask = nil
            await act { try await update.run(change.id, isConfirmed: true, reviewed: change.reviewed) }
        case .revert(let change):
            self.ask = nil
            await act { try await update.revert(change.id, isConfirmed: true, reviewed: change.reviewed) }
        }
    }

    public func dismissAsk() {
        if ask != nil { ask = nil }
    }

    @discardableResult
    public func addSource(_ text: String) async -> String? {
        let config = places.config
        let fetch = places.fetch
        let now = clock.now()
        let added = await Self.run {
            let source = try await StoreSource.read(text, keptIn: config.keptStores, fetch: fetch)
            return (source: source, said: try await source.add(to: config, fetch: fetch, now: now))
        }
        switch added {
        case .failure(let error):
            return SpotsModel.reason(error)
        case .success(let added):
            await changed()
            await read()
            if let source = sources.first(where: { $0 == added.source }) { choose(.source(source)) }
            toast(ToastNote(words: added.said.trimmingCharacters(in: .newlines)))
            return nil
        }
    }

    public func locate(_ source: StoreSource, at folder: URL) async {
        if let failure = await addSource(folder.path) {
            toast(.failure(failure))
            return
        }
        await removeSource(source)
    }

    public func removeSource(_ source: StoreSource) async {
        let config = places.config
        let address = source.address
        await act { try StoreSource.remove(address, from: config) }
    }

    public func retry(_ source: StoreSource) async {
        guard let github = source.github else { return }
        let fetch = places.fetch
        let now = clock.now()
        let name = source.name
        await act {
            try await github.refresh(fetch: fetch, now: now, force: true)
            return "Fetched \(name) from GitHub."
        }
    }

    private func act(_ work: @escaping @Sendable () async throws -> String) async {
        switch await Self.run(work) {
        case .success(let said):
            await changed()
            await read()
            if let id = page?.id { await load(id) }
            toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))
        case .failure(let error):
            toast(.failure(SpotsModel.reason(error)))
        }
    }

    private func match() {
        let next = shelves[place]?.matching(SearchQuery(text: query)) ?? []
        if next != cards { cards = next }
        let grouped = StoreGroup.of(next, at: place)
        if grouped != groups { groups = grouped }
        let said = place == .mine ? StoreGroup.summary(of: shelves[.mine]?.all ?? []) : ""
        if said != summary { summary = said }
    }

    @concurrent
    private nonisolated static func run<T: Sendable>(_ work: @Sendable () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await work()) } catch { return .failure(error) }
    }

    private nonisolated static func sources(in places: AppPlaces, config: Config, opened: StoreSource?) -> [StoreSource] {
        places.foundStores(in: config) + [opened].compactMap { $0 }
    }

    @concurrent
    private nonisolated static func read(_ places: AppPlaces, opened: StoreSource?) async -> StoreRead {
        let tookUpdates = await SpotUpdate(places: places).takeEachWithNoNewPower()
        let config = places.config.read()
        let sources = sources(in: places, config: config, opened: opened)
        let mine = SpotCatalog(places: places, config: config, stores: []).items.filter(\.isAdded).map { StoreCard(id: $0.id, spot: $0.spot, mark: StoreMark(of: $0)) }
        let had = Set(mine.map(\.id))
        var cards: [StorePlace: [StoreCard]] = [.mine: mine]
        for source in sources {
            cards[.source(source)] = source.spots().compactMap { file in
                file.spots.first.map { StoreCard(id: file.id, spot: $0, mark: had.contains(file.id) ? .installed : nil) }
            }.sorted { $0.spot.comesBefore($1.spot) }
        }
        return StoreRead(sources: sources, states: Dictionary(uniqueKeysWithValues: sources.map { ($0, $0.readState()) }.filter { $0.1 != .ready }), cards: cards, tookUpdates: tookUpdates)
    }

    @concurrent
    private nonisolated static func page(_ id: String, at place: StorePlace, _ places: AppPlaces, opened: StoreSource?, swift: SwiftProgram, now: Date) async -> StorePage? {
        let config = places.config.read()
        let folder = places.spots
        let own = SpotCatalog(places: places, config: config, stores: []).items.first { $0.id == id && $0.isAdded }
        let button = StoreButton(of: own)
        switch place {
        case .mine:
            guard let own else { return nil }
            let review = (try? folder.scan()).flatMap { try? ReviewSpot(spot: SpotPackage(sharing: own.spot, from: $0), folder: folder.url, core: folder.core) }
            let entry = own.origin == .core ? nil : (try? places.lock.entries())?.first { $0.holds(id) }
            let from = own.origin == .core ? "From Openspot" : entry.map { "From \(name(ofSource: $0, in: places, config: config))" } ?? "Yours"
            let text = readme(beside: own.spot)
            return StorePage(
                id: id, spot: own.spot, from: from, updated: own.version?.updatedLine(now: now), readme: text.lines, shown: text.shown,
                trust: review?.lines ?? [], uses: uses(of: own.spot), button: button, hasSample: SpotSample.exists(for: own.spot, runsScript: true), runsSample: true,
                preview: StorePreview(of: own.spot), files: files(review?.lines, beside: own.spot)
            )
        case .source(let chosen):
            guard let source = sources(in: places, config: config, opened: opened).first(where: { $0 == chosen }),
                  let spot = source.spots().first(where: { $0.id == id })?.spots.first else { return nil }
            let spotFolder = spot.url.deletingLastPathComponent()
            let review = try? ReviewSpot(
                spot: SpotPackage(paths: [spotFolder.lastPathComponent], in: spotFolder.deletingLastPathComponent()), folder: folder.url, core: folder.core
            )
            let text = readme(beside: spot)
            let lacksTools = !source.isBuiltIn && builds(spot) ? !(await swift.hasTools()) : false
            let needs = lacksTools
                ? [ReviewLine(title: ReviewLine.needsTitle, words: ["The Command Line Tools, to build its Swift. Run `xcode-select --install`."])] : []
            return StorePage(
                id: id, spot: spot, from: "From \(source.from)", updated: (try? SpotVersion(of: spotFolder))?.updatedLine(now: now),
                readme: text.lines, shown: text.shown, trust: needs + (review?.lines ?? []), uses: uses(of: spot), button: button == .locked ? .installed : button,
                hasSample: SpotSample.exists(for: spot, runsScript: false), runsSample: false, preview: StorePreview(of: spot),
                files: files(review?.lines, beside: spot)
            )
        }
    }

    private nonisolated static func builds(_ spot: Spot) -> Bool {
        ([spot.url.path] + spot.views.values + spot.sources).contains { ($0 as NSString).pathExtension == SwiftProgram.sourceExtension }
    }

    private nonisolated static func uses(of spot: Spot) -> [SpotStanding.UseNeeds] {
        SpotStanding(spot, written: KeptCalls.shared.read(spot), statuses: [:], last: [:], refused: [:]).uses
    }

    private nonisolated static func files(_ lines: [ReviewLine]?, beside spot: Spot) -> [StoreFile] {
        StoreFile.read(lines?.first(where: \.isFiles)?.words ?? [], in: spot.url.deletingLastPathComponent().deletingLastPathComponent())
    }

    private nonisolated static func readme(beside spot: Spot) -> (lines: [String], shown: [StoreReadmeLine]) {
        let lines = SpotReadme.lines(at: SpotReadme.url(beside: spot.url))
        let shown = StoreReadmeLine.paragraphs(lines)
        return (lines, shown.first == .heading(level: 1, text: spot.name) ? Array(shown.dropFirst()) : shown)
    }

    private nonisolated static func name(ofSource entry: SpotLock.Entry, in places: AppPlaces, config: Config) -> String {
        let origin = places.lock.origin(of: entry)
        if origin.isBuiltIn, let builtIn = places.builtInStore { return builtIn.name }
        if case .github(let store, _) = origin { return StoreSource.github(store).name }
        let folder = URL(fileURLWithPath: entry.source).standardizedFileURL.deletingLastPathComponent()
        return places.foundStores(in: config).first { $0.url.path == folder.path }?.name ?? folder.lastPathComponent
    }

    @concurrent
    private nonisolated static func review(_ id: String, at place: StorePlace, _ places: AppPlaces, opened: StoreSource?, now: Date) async -> Result<StoreReview?, Error> {
        Result {
            let config = places.config.read()
            let sources = sources(in: places, config: config, opened: opened)
            let chosen = place.source.flatMap { place in sources.first { $0 == place } }
            guard let install = try SpotCatalog(places: places, config: config, stores: sources).install(id, in: places, from: chosen) else { return nil }
            let source = chosen ?? sources.first { $0.fetch(id) != nil }
            return StoreReview(
                name: install.name, from: "From \(source?.name ?? install.source.deletingLastPathComponent().lastPathComponent)",
                updated: (try? SpotVersion(of: install.source))?.updatedLine(now: now), lines: try install.review().lines, clash: nil, install: install,
                clashes: install.clashes()
            )
        }
    }
}
