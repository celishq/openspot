import Foundation
import Observation

@MainActor
@Observable
public final class SpotsModel {
    public struct FormSession {
        public let id = UUID()
        public var draft: FormDraft
        public let entry: Entry
        public let action: CommandAction
        public let item: SpotItem?
        public let openedSheet: Bool
        var page: FlowSheet?
        var isPage = false

        public var route: String? {
            isPage ? page?.route : nil
        }
    }

    static let searchLimit = 8
    public static let dragWatchPause: Duration = .milliseconds(16)
    private static let loadLimit: TimeInterval = 2
    private static let loadPause: TimeInterval = 0.02
    public static let dropPause: Duration = .milliseconds(300)

    public private(set) var fieldSheet: String? {
        didSet { takeCards() }
    }

    public func entry(_ id: String) -> Entry? {
        let entries = entries
        return entryPlaces[id].map { entries[$0] }
    }

    private func takeCards() {
        let next = entries.filter { $0.id != fieldSheet }
        guard next != cards else { return }
        cards = next
        takeContextMenuOrders()
    }
    @ObservationIgnored private var entryPlaces: [String: Int] = [:]
    public private(set) var cards: [Entry] = []
    public var entries: [Entry] = [] {
        didSet {
            entryPlaces = Dictionary(entries.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
            takeCards()
            takeDesktop()
            spotListIsStale = true
            askAnswers()
            showVisible()
            prepareCardGlyphs()
            takeNewCards()
            takeHubItems()
        }
    }
    public var query = "" {
        didSet {
            guard query != oldValue else { return }
            noteQuery()
            if trimmedQuery.isEmpty { noteMiss() }
            cardPick = .first
            askAnswers()
            showVisible()
        }
    }
    public internal(set) var visible: [Entry] = []
    @ObservationIgnored private var cardGlyphs: [String] = []
    @ObservationIgnored var growingSheet: String?
    @ObservationIgnored public var changeAtQuit: StateChange?
    @ObservationIgnored var spotList = ItemList()
    @ObservationIgnored var spotListIsStale = true
    @ObservationIgnored var hoveredItem: String?
    @ObservationIgnored var holdsRows = false
    @ObservationIgnored var leavingCards: Set<String> = []
    @ObservationIgnored var commands = CommandIndex()
    public internal(set) var slash: SlashCommand?
    @ObservationIgnored var content = PanelContent.cards
    public internal(set) var attachments = AttachmentStack() {
        didSet {
            let covered = attachments.layout.spreadCount > AttachmentStack.pile
            if isFieldCovered != covered { isFieldCovered = covered }
        }
    }
    public internal(set) var isAttachmentHidden = false
    @ObservationIgnored var isAttachmentOpen = false
    public private(set) var isFieldCovered = false
    public let peekPane = PeekPane()
    public let incomingDrop = IncomingDrop()
    @ObservationIgnored let attachmentWatch = Delay()
    @ObservationIgnored var spotListBuilds = 0
    @ObservationIgnored var visibleUpdates = 0
    @ObservationIgnored var missedSearch = MissedSearch()
    @ObservationIgnored var panelSearch = PanelSearch()
    @ObservationIgnored var foundSpots: [Entry] = []
    public internal(set) var placements: [SpotPlacement] = [] {
        didSet { takePlacements() }
    }
    @ObservationIgnored var isPanelHidden = true
    @ObservationIgnored var heldLayout: Theme.Layout?
    @ObservationIgnored var laidOut: Theme.Layout?
    @ObservationIgnored var takenTheme = Theme()
    public internal(set) var panel = PanelLayout() {
        didSet {
            guard panel != oldValue else { return }
            widen()
        }
    }
    public internal(set) var backdropSheet: SpotRun?
    public private(set) var panelHeight = PanelHeight()
    public internal(set) var fieldRoom: CGFloat = 0
    @ObservationIgnored private var roomBelow: CGFloat = 0
    @ObservationIgnored var ownPlacements: [SpotPlacement]?

    public func take(roomBelow room: CGFloat) {
        guard room != roomBelow else { return }
        roomBelow = room
        takePlacements()
    }

    func takePlacements() {
        takeSelection()
        let own = ownPlacements ?? placements
        let open = drag?.openRows.around(own) ?? OpenRows(in: panel, under: own)
        if open != openRows { openRows = open }
        let shown = SpotPlacement.height(of: placements)
        let cards = content.isFixed && isArranging ? max(open.height, shown) : shown
        let height = PanelHeight(cards: cards, fieldRoom: roomAboveCards, in: heightPlace)
        if height != panelHeight { panelHeight = height }
        if isHubOpen, gesture == nil { hub.pane.take(panel: CGSize(width: panel.width, height: height.window - 2 * SpotTokens.halo)) }
        takeShade()
    }

    private var heightPlace: PanelHeight.Place {
        if isHubOpen { return .hub }
        return content.isFixed ? .panel(roomBelow: roomBelow) : .search(roomBelow: roomBelow)
    }

    @ObservationIgnored var cardPick = CardPick.first {
        didSet { takeSelection() }
    }
    private var selectedIndex: Int? = 0 {
        didSet { takeShade() }
    }
    public var selection: PanelSelection {
        get { selectedIndex.map(PanelSelection.card) ?? .nothing }
        set {
            cardPick = switch newValue {
            case .card(let index): visible.indices.contains(index) ? .entry(visible[index].id) : .first
            case .nothing: .nothing
            }
        }
    }

    private func takeSelection() {
        let first = panel.first(in: placements) ?? 0
        let next: Int? = switch cardPick {
        case .first: first
        case .entry(let id): visible.firstIndex { $0.id == id } ?? selectedIndex.flatMap { visible.indices.contains($0) ? $0 : nil } ?? first
        case .nothing: nil
        }
        if next != selectedIndex { selectedIndex = next }
    }

    func select(_ id: String) {
        if visible.contains(where: { $0.id == id }) { cardPick = .entry(id) }
    }

    @ObservationIgnored var trashing: Set<URL> = []
    public private(set) var openSheetID: String? {
        didSet {
            guard openSheetID != oldValue else { return }
            hoveredItem = nil
            if let page = form?.page, page.spot != openSheetID { form = nil }
        }
    }
    public internal(set) var locks: [String: AccessLock] = [:]
    @ObservationIgnored var walk = AccessWalk()
    @ObservationIgnored var grantWatch: Task<Void, Never>?
    @ObservationIgnored var frontApp: String?
    @ObservationIgnored var lockRead: Task<Void, Never>?
    public internal(set) var flow = Flow() {
        didSet {
            for gone in Set(oldValue.pages).subtracting(flow.pages) { runsByID[gone.spot]?.forget(route: gone.route) }
            noteFlow(from: oldValue)
        }
    }
    @ObservationIgnored var park = Park()
    @ObservationIgnored var session: Session?
    @ObservationIgnored var window = SessionWindow()
    @ObservationIgnored var sessionRead = SessionRead.idle
    public internal(set) var textSelections = 0
    public internal(set) var flowEdges = FlowEdges()
    public internal(set) var closingSheet: ClosingSheet?
    @ObservationIgnored var edgeStep = 0
    @ObservationIgnored var landedStep = -1
    @ObservationIgnored var waitingPush = false
    public internal(set) var transition = SheetTransition() {
        didSet {
            if transition.id != nil, transition.id != oldValue.id || (transition.phase == .closing && oldValue.phase != .closing), cardScroll != panelScroll { cardScroll = panelScroll }
            holdBackdropSheet()
            if transition.phase != .closing, closingSheet != nil { closingSheet = nil }
            let shown = transition.shown
            if shown != openSheetID {
                openSheetID = shown
                recordAskedField()
                takeMode()
            }
            let moving = transition.isMoving ? transition.id : nil
            if moving != (oldValue.isMoving ? oldValue.id : nil) {
                runs.opening.moving = moving
            } else if moving != nil, transition.phase != oldValue.phase {
                runs.opening.restart()
            }
        }
    }
    @ObservationIgnored public var closingPick: (item: SpotItem, entry: Entry)?
    public let runs: SpotRuns
    public let toasts: Toasts
    public let waitLine: WaitLine
    public var reviewed: ReviewSpot?
    @ObservationIgnored var accountSheet: AccountSheet?
    @ObservationIgnored public internal(set) var sharedSpot: SharedSpot?
    @ObservationIgnored var setupReview: SetupReview?
    @ObservationIgnored var sharing: Set<String> = []
    public var isFirstLaunch = false
    public var isShown = false {
        didSet {
            takeCardsPlay()
            if isShown, !oldValue { startShowMotion() }
        }
    }
    @ObservationIgnored let showMotion = Delay()
    @ObservationIgnored var showLength: TimeInterval?
    @ObservationIgnored var heldArrivals: [(value: Thing, id: String, until: Date?)] = []
    @ObservationIgnored let attachmentEnd: Delay
    @ObservationIgnored let landingEnd: Delay
    @ObservationIgnored let attachmentPose: DueWatch
    public var isWarming = false
    public var isAsking = false

    public var entryKey = Shortcut.standard
    public var recording: String? {
        didSet {
            keys.clear()
            takeMode()
        }
    }
    public let keys = KeyRecording()
    @ObservationIgnored var entryKeyIsOff = false
    @ObservationIgnored var askedAnswer: String?
    @ObservationIgnored var askedRecording: String?

    public func hold(_ modifiers: Shortcut.Modifiers) {
        holdCommand(modifiers.contains(.command))
        holdOption(modifiers.contains(.option))
        guard recording != nil, let code = keys.hold(modifiers) else { return }
        record(code: code, modifiers: modifiers)
    }

    public func releaseKey() {
        keys.release()
    }

    public func appCameToFront(_ name: String) {
        guard recordsField else { return }
        keys.appCameToFront(name)
    }

    public func inputSourceChanged() {
        guard recordsField else { return }
        keys.inputSourceChanged()
    }
    public internal(set) var mode = WindowMode.panel {
        didSet { takeCardsPlay() }
    }
    public private(set) var cardsPlay = false
    @ObservationIgnored var panelSeen: Date?
    @ObservationIgnored var usedCards: Set<String> = []
    @ObservationIgnored var desktopCards: [DesktopCard] = []

    private func takeCardsPlay() {
        let next = isShown && mode == .panel
        if next != cardsPlay { cardsPlay = next }
    }
    public internal(set) var menuSession: ActionMenuSession? {
        didSet {
            let isOpen = menuSession != nil && menuSession?.phase != .closing
            if isOpen != isMenuOpen {
                isMenuOpen = isOpen
                takeMode()
            }
            let isGrown = menuSession?.isGrown == true
            if isGrown != isMenuGrown { isMenuGrown = isGrown }
            let onChip = menuSession?.target.chip != nil
            if onChip != isChipMenu { isChipMenu = onChip }
            followPanelScroll()
            takeShade()
            guard menuSession == nil else { return }
            if menuFrame != nil { menuFrame = nil }
        }
    }
    public private(set) var isMenuOpen = false
    public private(set) var isMenuGrown = false
    public private(set) var isChipMenu = false
    public internal(set) var contextMenuOrders: [ContextMenuOrder] = []
    public internal(set) var menuDemo: MenuDemo? {
        didSet { takeShade() }
    }
    public internal(set) var demoType = Thing.ContentType.file
    public internal(set) var placeDemo: PlaceDemo? {
        didSet { takeShade() }
    }
    @ObservationIgnored var panePreview: PanePreview?
    public private(set) var panelShade = PanelShade()
    public internal(set) var hubDrop: SpotDrop?

    private func takeShade() {
        var next = PanelShade()
        if let menuSession, openSheetID == nil {
            let isRowMenu = isHubOpen && hub.session.menuRow != nil
            let leaving = isChipMenu ? nil : isRowMenu ? visible.firstIndex { $0.id == menuSession.target.entry.id } : selection.card
            next = PanelShade(over: placements, leaving: leaving, isOn: menuSession.isGrown)
        } else if let menuDemo {
            next = PanelShade(over: placements, under: MenuDemo.place.rect, isOn: menuDemo.isGrown)
        } else if let placeDemo {
            next = PanelShade(over: placements, under: placeDemo.covers, isOn: true)
        }
        if next != panelShade { panelShade = next }
    }
    public internal(set) var menuFrame: ActionMenuFrame?
    public internal(set) var menuContentHeight: CGFloat = 0
    public internal(set) var panelHint = HintWords("")
    public internal(set) var sheetHint = HintWords("")
    @ObservationIgnored var hintIsForArranging = false
    @ObservationIgnored var followsHint = false
    @ObservationIgnored public internal(set) var hintTakes = 0
    @ObservationIgnored var peekTakes = 0
    @ObservationIgnored var hintIsStale = false
    @ObservationIgnored var pressDepth = 0
    @ObservationIgnored var pressChange: PressChange?
    public var form: FormSession? {
        didSet {
            let rect = form.map { $0.draft.pickedField.map { SpotTokens.choiceRect(options: $0.options.count) } ?? SpotTokens.formRect($0.draft.form) }
            if rect != formRect { formRect = rect }
            let hasChoices = form?.draft.choices != nil
            if hasChoices != formHasChoices { formHasChoices = hasChoices }
            let pickWord = form?.draft.isWhole == true ? nil : form?.draft.pickedField?.label
            if pickWord != formPickWord { formPickWord = pickWord }
            let isMultiple = form?.draft.isMultiple == true
            if isMultiple != formIsMultiple { formIsMultiple = isMultiple }
            let hint = KeyRow.hint(of: formRows)
            if hint != formHint { formHint = hint }
            takeMode()
        }
    }
    public private(set) var formRect: CGRect?
    public private(set) var formHasChoices = false
    public private(set) var formIsMultiple = false
    public private(set) var formPickWord: String?
    public internal(set) var formSaving: String?
    public internal(set) var settingsForm: FormSession?
    public private(set) var formHint = HintWords("")
    @ObservationIgnored var pendingAsk: UUID?
    public internal(set) var hubState = HubState.closed {
        didSet { takeArranging(wasArranging: oldValue == .front || isQuickArranging) }
    }
    public internal(set) var isQuickArranging = false {
        didSet { takeArranging(wasArranging: oldValue || hubState == .front) }
    }
    public var isArranging: Bool { isHubOpen || isQuickArranging }
    public var isHubOpen: Bool { hubState == .front }
    public var isPanelOverHub: Bool { hubState == .underPanel }
    @ObservationIgnored var frontAtEnd: FrontSurface?
    public var showsBackdrop: Bool { !isHubOpen }
    var command = CommandHold.up
    @ObservationIgnored var leftOut: Set<String> = []
    public private(set) var openRows = OpenRows(in: PanelLayout(), under: [])
    var offPanelSpots = 0
    public internal(set) var isPanelFixed = true
    public var tip: SpotTip?
    public internal(set) var pointedCard: String?
    var shakes: [String: Int] = [:]
    @ObservationIgnored public internal(set) var gesture: SpotGesture? {
        didSet {
            if gesture?.drag != drag { drag = gesture?.drag }
            if gesture?.resize != resize { resize = gesture?.resize }
        }
    }
    public private(set) var drag: SpotDrag?
    public private(set) var resize: SpotResize?
    public let lift = SpotLift()
    public internal(set) var carry: SpotCarry? {
        didSet {
            if carry?.entry.id != carried { carried = carry?.entry.id }
            hub.session.lift(carry?.leavesSlot == true ? carried : nil)
        }
    }
    public private(set) var carried: String?
    @ObservationIgnored public var dragRest: Duration = .milliseconds(100)
    @ObservationIgnored var letGo: String?
    @ObservationIgnored var dragLanding: (cell: PanelCell, delay: Delay)?
    @ObservationIgnored public internal(set) var panelScroll: CGFloat = 0
    var menuScroll: CGFloat = 0
    public internal(set) var cardScroll: CGFloat = 0
    @ObservationIgnored var pointerMove: CGSize?
    @ObservationIgnored var resizeGrip = CGPoint(x: SpotTokens.resizeHandle, y: SpotTokens.resizeHandle)
    @ObservationIgnored public private(set) var defaultArrangement = SpotChoices()
    @ObservationIgnored private(set) var defaultSearchOrder: [String] = []
    @ObservationIgnored private(set) var defaultActionOrder = ActionOrder()
    public internal(set) var searchSources: [SearchSource] = []
    public internal(set) var aliasWords: [String: String] = [:]
    @ObservationIgnored var answersBelow: Set<String> = []
    public internal(set) var hiddenSources: [SearchSource] = []
    public internal(set) var flashIcon: Icon?
    @ObservationIgnored public var flashPause: Duration = .milliseconds(1500)
    @ObservationIgnored let flashWatch = Delay()
    @ObservationIgnored private var scanned: [Spot] = []
    public internal(set) var hubStore: Store?
    @ObservationIgnored var storeOpening: Task<Void, Never>?
    @ObservationIgnored var storeAhead: Store?
    @ObservationIgnored var storeWatch: StoreWatch?
    @ObservationIgnored public let hub = HubBook()
    @ObservationIgnored private var load = SpotLoad.empty
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private(set) var lastScan = ScanResult(files: [], refused: [])
    @ObservationIgnored private var allowed: [SpotLock.Entry] = []
    @ObservationIgnored private var loaded: (stamp: [String: FileStamp], hosted: [Spot], allowed: [SpotLock.Entry])?
    @ObservationIgnored private(set) var kept = KeptConfig() {
        didSet {
            if kept.config.settings != oldValue.config.settings { runs.take(settings: kept.config.settings) }
            if kept.config.actionOrder != oldValue.config.actionOrder { takeContextMenuOrders() }
            if kept.config.channelsServer != oldValue.config.channelsServer { files.fetch.choice.take(api: files.chosen(in: kept.config).api) }
        }
    }
    @ObservationIgnored private(set) var panelBuilds = 0
    @ObservationIgnored private var fileStamps: [String: FileStamp] = [:]

    @ObservationIgnored public unowned let host: SpotsHost
    @ObservationIgnored public let files: AppPlaces
    @ObservationIgnored public let channels: Channels
    @ObservationIgnored public let settingsBook = SettingsBook()
    @ObservationIgnored private(set) var assignedKeys = SharedKeys()
    @ObservationIgnored var floatHold: FloatHold?
    @ObservationIgnored var floatCycle: Task<Void, Never>?

    public init(host: SpotsHost, files: AppPlaces = .standard, runs: SpotRuns? = nil) {
        self.host = host
        self.files = files
        let defaults = files.readDefaultConfig()
        defaultArrangement = defaults.arrangement
        defaultSearchOrder = defaults.search.order ?? []
        defaultActionOrder = defaults.actionOrder
        let runs = runs ?? SpotRuns(
            recent: { files.recent(of: $0) },
            prepare: { [unowned host] in await host.prepare($0, glyphs: $1) },
            log: files.log,
            stats: files.stats,
            timers: files.timers,
            schedule: files.schedule,
            timeline: files.timeline,
            timelineKey: files.timelineKey,
            timelineLock: Timeline.lockAfter
        )
        self.runs = runs
        channels = Channels(store: files.channels, file: files.openMessages, clock: runs.clock)
        panelSeen = files.readPanelSeen()
        toasts = Toasts(clock: runs.clock)
        waitLine = WaitLine(clock: runs.clock)
        attachmentEnd = Delay(clock: runs.clock)
        landingEnd = Delay(clock: runs.clock)
        attachmentPose = DueWatch(clock: runs.clock)
        self.runs.secrets = files.secrets
        self.runs.fetch = runs.fetch.sharing(files.fetch.choice)
        self.runs.onReport = { [weak self] id, report in self?.take(report, of: id) }
        channels.deliver = { [weak runs] in runs?.deliver($0) }
        channels.onLostAnswer = { [weak self] channel, why in self?.toast(ToastNote(words: "Your answer to \(channel) wasn't sent. \(why)")) }
        self.runs.onChannelChange = { [weak channels] in channels?.take($0) }
        self.runs.onJoin = { [weak self] one, other in self?.askJoin(of: one, and: other) }
        self.runs.onHeldRun = { [weak self] id in self?.askHeldRun(of: id) }
        self.runs.partsArrival = { [weak self] id, movesLayout, bring in
            guard let self else { return bring() }
            if movesLayout, !(transition.id == id && transition.isOpen) { return change(isShown && openSheetID == id ? .move : nil, bring) }
            bringParts(of: id, bring)
        }
        settingsBook.model = self
    }

    public var config: Config {
        kept.config
    }

    var settingsBasis: SettingsBasis {
        SettingsBasis(scan: lastScan, config: config, lastUses: runs.usage.lastUses)
    }

    public var arrangement: SpotChoices {
        kept.config.arrangement
    }

    public var folder: SpotsFolder {
        files.spots
    }

    public var runsByID: [String: SpotRun] {
        runs.byID
    }

    public var actCount: Int {
        runs.acts.count
    }

    public func beginFirstLaunch() async {
        isFirstLaunch = true
        if runs.sheet(for: .firstLaunch) == nil { await reload() }
        if let first = runs.sheet(for: .firstLaunch), isWarming {
            pushFirst(first, moving: false) { [weak self] _ in self?.host.present() }
        } else {
            if let first = runs.sheet(for: .firstLaunch) { push(FlowSheet(spot: first)) }
            host.present()
        }
        do {
            let starting = files.readStartingSet()
            try files.config.begin(naming: starting.all)
            seePanel()
        } catch {
            toast(.failure("Openspot could not save the spots. \(Self.reason(error))"))
        }
        await reload()
        do {
            try keepStartingPanel()
        } catch {
            toast(.failure("Openspot could not save the panel. \(Self.reason(error))"))
        }
    }

    private func keepStartingPanel() throws {
        let chosen = cards.filter { $0.item == nil && (arrangement.names($0.id) || defaultArrangement.names($0.id)) }
        _ = try files.config.change { config in
            config.arrangement.arrange(chosen.map(\.id))
            for card in chosen {
                config.arrangement.set(isOnPanel: card.wantsPanel, of: card.id)
                config.arrangement.set(size: card.ownSize, of: card.id)
            }
        }
    }

    public func reload() async {
        let previous = loading
        let config = files.config
        let folder = folder
        let secrets = files.secrets
        let lock = files.lock
        let task = Task {
            await previous?.value
            let start = kept
            let (next, load, allowed) = await Self.read(config, folder, secrets, lock)
            self.load = load
            self.allowed = allowed
            reload(patching: nil, to: kept == start ? next : kept)
        }
        loading = task
        await task.value
        readLocks()
    }

    @concurrent
    private nonisolated static func read(_ config: ConfigFile, _ folder: SpotsFolder, _ secrets: SecretStore, _ lock: SpotLock) async -> (KeptConfig, SpotLoad, [SpotLock.Entry]) {
        _ = try? secrets.read()
        return (config.readKept(), KeptScan.shared.load(folder), (try? lock.entries()) ?? [])
    }

    func reload(patching ids: Set<String>?, to next: KeptConfig) {
        let config = next.config
        let isSameConfig = config == kept.config
        host.applyConfig(config)
        kept = next
        let folder = files.spots
        let hosted = hostedSpots
        guard loaded.map({ $0.stamp != load.stamp || $0.hosted != hosted || $0.allowed != allowed }) ?? true || !isSameConfig else { return holdAssignedKeys(config) }
        var scan = ((try? load.result(hosted: hosted)) ?? ScanResult(files: [SpotFile(id: "openspot", spots: hosted)], refused: [])).allowing(allowed)
        let faults = load.faultSpots(of: scan)
        if !faults.isEmpty { scan.files.append(SpotFile(id: FaultSpot.fileID, spots: faults)) }
        scan.addSettings(in: files.config, read: config, defaults: defaultArrangement)
        var stamps: [String: FileStamp] = [:]
        for script in scan.scripts where script.host == nil { stamps[script.id] = load.stamp(of: script) }
        let unreviewed = scan.spots.filter { spot in
            spot.triggers.runsAlone && spot.host == nil && !spot.isBuiltIn && !folder.isCore(spot) && !allowed.contains { $0.holds(spot.id) }
        }
        let live = scan.live
        runs.take(live, menuBar: live.menuBar(by: config.arrangement, over: defaultArrangement), desktop: live.desktop(by: config.arrangement), stamps: stamps, unreviewed: Set(unreviewed.map(\.id)), off: Set(scan.spots.filter(\.isOff).map(\.id)))
        lastScan = scan
        loaded = (load.stamp, hosted, allowed)
        let others = ids.map { ids in { (stamps: [String: FileStamp]) in stamps.filter { !ids.contains($0.key) } } }
        let isOnlyNamed = others.map { $0(stamps) == $0(fileStamps) } ?? false
        let isInstalledSetChanged = Set(live.spots.map(\.url)) != Set(scanned.map(\.url)) || stamps != fileStamps
        fileStamps = stamps
        holdAssignedKeys(config)
        if panel != config.panel { panel = config.panel }
        if let store = hubStore, isInstalledSetChanged { Task { await store.read() } }
        scanned = live.spots
        if panelSeen == nil { seePanel() }
        if let ids, isOnlyNamed { patchEntries(ids) } else { rebuildEntries() }
        takeDesktop()
        settingsBook.refresh()
    }

    public func spotsChanged() async {
        let stamps = fileStamps
        await reload()
        guard isShown else { return }
        for entry in entries where entry.spot.triggers.showsOnPanel && fileStamps[entry.id] != stamps[entry.id] {
            runsByID[entry.id]?.show(need: .change, tells: false)
        }
    }

    public func showPlayground(at place: PlaygroundPlace?) async -> Bool {
        await host.showPlayground(at: place)
    }

    public func reveal(_ id: String) async -> Bool {
        await reload()
        return showCard(id)
    }

    func showCard(_ id: String) -> Bool {
        guard let entry = card(id: id) else { return false }
        closeMenu()
        form = nil
        bringPanel()
        if openSheetID != nil { closeSheet(moving: false) }
        showWindow()
        takeQuery(visible.contains { $0.id == id } ? "" : entry.state.title)
        cardPick = .first
        select(id)
        return true
    }

    public func configChanged(_ change: ConfigChange, to sent: KeptConfig) {
        let next = files.config.readKept(unlessCurrent: sent)
        let reached = runs.settings
        if next.config.stores != config.stores, let store = hubStore { Task { await store.read() } }
        if case .spots(let ids) = change {
            reload(patching: Set(ids), to: next)
            return
        }
        if take(next, changing: change.sections) {
            switch change {
            case .keys:
                host.applyConfig(config)
                holdAssignedKeys(config)
            case .spots, .value:
                break
            }
        }
        if case .value(let spot, _) = change { lightChange(of: spot) }
        if case .value(let spot, let caller) = change {
            if let run = runsByID[spot], run.isWanted, caller != spot || run.spot.folders(in: reached) != run.spot.folders(in: runs.settings) { run.show(need: .change) }
        }
        runs.showSearchRows()
    }

    func write(_ section: Config.Section, _ work: (inout Config) throws -> Void) throws {
        take(try files.config.change(from: kept, work), changing: [section])
    }

    @discardableResult
    private func take(_ next: KeptConfig, changing sections: Set<Config.Section>) -> Bool {
        guard next.config.sections(differingFrom: config).isSubset(of: sections) else {
            reload(patching: nil, to: next)
            return false
        }
        kept = next
        takeSearchSources()
        settingsBook.rebuild()
        return true
    }

    private func patchEntries(_ ids: Set<String>) {
        let named: (Spot) -> Bool = { ids.contains($0.id) || ids.contains(SpotsFolder.coreID(of: $0)) }
        var next = entries.filter { !named($0.spot) }
        for (index, spot) in ordered().enumerated() where named(spot) {
            next.insert(Entry(spot: spot, run: runs.byID[spot.id], choice: arrangement, defaults: defaultArrangement, isCore: folder.isCore(spot), isOwn: folder.isOwn(spot)), at: min(index, next.count))
        }
        if next != entries { entries = next }
        takeSearchSources()
    }

    private func prepareCardGlyphs() {
        let glyphs = entries.compactMap(\.spot.glyph)
        guard glyphs != cardGlyphs else { return }
        cardGlyphs = glyphs
        host.prepareCards(glyphs: glyphs)
    }

    public func rebuildEntries() {
        panelBuilds += 1
        let folder = folder
        let next = ordered().map { Entry(spot: $0, run: runs.byID[$0.id], choice: arrangement, defaults: defaultArrangement, isCore: folder.isCore($0), isOwn: folder.isOwn($0)) }
        let field = next.first { $0.spot.growsFromField }?.id
        if field != fieldSheet { fieldSheet = field }
        if next != entries { entries = next }
        takeSearchSources()
    }

    public func pictured(_ id: String) -> Entry? {
        entries.first { $0.id == id } ?? scanned.first { $0.id == id }.map { Entry(spot: $0, run: runs.byID[$0.id]) }
    }

    private func ordered() -> [Spot] {
        let sorted = scanned.stablySorted(by: \.order)
        return arrangement.ordered(defaultArrangement.ordered(sorted)).filter { !trashing.contains($0.url) }
    }

    public func panelWillShow(forDrag: Bool = false) {
        asOnePress {
            incomingDrop.openedPanel = forDrag
            isPanelHidden = false
            readLocks()
            readGrant()
            settingsBook.readRows()
            readHubAhead()
            finishPick()
            resumePark()
            cardPick = .first
            openAttachment()
            askAnswers()
            host.nextFrame { [weak self] in
                self?.isShown = true
                self?.recordAskedField()
            }
        }
    }

    public func panelWillHide() {
        asOnePress {
            if cardsPlay, !newCards.isEmpty || !usedCards.isEmpty { seePanel() }
            if !isPanelOverHub { parkPanel() }
            dropPeekNow()
            holdCommand(false)
            endSpread()
            if attachments.spreads { attachments.fold() }
            hideAttachments()
            pendingAsk = nil
            stopRecording()
            closeMenu()
            endArranging(moving: false)
            if isPanelOverHub {
                runs.isPanelClosing = false
                return lowerPanel()
            }
            shutHub()
            isShown = false
            takeEntryKey()
        }
    }

    private func takeArranging(wasArranging: Bool) {
        guard isArranging != wasArranging else { return }
        takeMode()
        takePlacements()
    }

    public func waitForShows() async {
        let due = runs.clock.now().addingTimeInterval(Self.loadLimit)
        while runs.isShowing {
            let left = due.timeIntervalSince(runs.clock.now())
            guard left > 0 else { return }
            try? await runs.clock.sleep(.seconds(min(left, Self.loadPause)), nil)
        }
    }

    public func updateFound(_ version: String) {
        runs.raise(.named(EventName.appUpdate, value: version, showsEachSpot: true))
    }

    public func allows(_ reason: String) async -> Bool {
        await holdingFocus { await self.host.allows(reason) }
    }

    public func holdingFocus<Value>(_ work: () async -> Value) async -> Value {
        isAsking = true
        let value = await work()
        isAsking = false
        if isShown { host.takeFocus() }
        return value
    }

    public func quit() {
        channels.stop()
        runs.quit()
        switch changeAtQuit {
        case .forget: try? AppState(places: files).forget()
        case .restore(let backup): try? AppState(places: files).restore(backup)
        case nil: break
        }
    }

    private func holdAssignedKeys(_ config: Config) {
        assignedKeys = lastScan.shared(config.keys)
        host.hold(assignedKeys.held)
    }

    private func take(_ report: SpotRun.Report, of id: String) {
        switch report {
        case .toast(let note): toast(note, of: note.kind == .failure && !note.isSent ? "" : id)
        case .dropToast(let toast): toasts.drop(toast, of: id)
        case .listChange:
            asOnePress {
                markFound(id)
                if mayMove(id) { updateVisible() }
            }
        case .cacheChange:
            if settingsBook.isOpen { settingsBook.readSettingItems(of: id) }
        case .answered:
            if holdsRows { asOnePress { updateVisible() } }
        case .parts:
            if id == openSheetID { recordAskedField() }
        case .frame:
            markFound(id)
            takeShape(of: id)
            if id == openSheetID { takeKeyField() }
            if runs.hangsEmpty(id) { land(id) }
        case .landed:
            host.land(id)
        case .closed:
            if let shown = openSheetID, runs.byID[shown]?.isOpen != true {
                showSheet(nil, moving: false)
                endFlow()
            }
        case .move(let move):
            self.move(move, in: id)
        case .refused(let item):
            shakes[Self.shakeKey(of: item, in: id), default: 0] += 1
        case .form(let form):
            showPageForm(form, of: id)
        case .pressForm(let form, let action):
            if let entry = entry(id) { showInPanel(form, of: CommandAction(id: action, title: form.title), on: Target(entry: entry, item: nil)) }
        case .attachment(let value, let key, let lasts):
            takeAttachment(value, of: AttachmentChip.id(of: id, key: key), until: lasts.map { runs.clock.now().addingTimeInterval($0) })
        case .attachmentFailed(let failure):
            failAttachment(failure, of: id)
        }
    }

    public func chooseFiles(for id: String) -> Bool {
        guard let run = runsByID[id], run.spot.takesDrops else { return false }
        host.chooseFiles(for: run.spot) { run.drop(Thing(files: FileKinds.Disk().read($0))) }
        return true
    }

    public nonisolated static func reason(_ error: Error) -> String {
        (error as? SpotError)?.reason ?? error.localizedDescription
    }
}
