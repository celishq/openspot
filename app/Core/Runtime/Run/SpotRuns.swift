import Foundation
import Observation

@MainActor
@Observable
public final class SpotRuns {
    public private(set) var byID: [String: SpotRun] = [:]
    public internal(set) var isPanelOpen = false {
        didSet { if isPanelOpen != oldValue { usage.panel(shown: isPanelOpen) } }
    }

    @ObservationIgnored var isPanelClosing = false {
        didSet { if oldValue, !isPanelClosing { byID.values.forEach { $0.showHeld() } } }
    }
    public private(set) var openID: String?
    public private(set) var floating: Set<String> = []
    private var hung: Set<String> = []
    @ObservationIgnored public private(set) var appearance = Style.Variant.dark
    public var dragged = FileKinds() {
        didSet {
            guard dragged != oldValue else { return }
            let takers = dragged.paths.isEmpty ? [] : Set(byID.filter { $0.value.spot.takes(Thing(files: dragged)) }.keys)
            if takers != dragTakers { dragTakers = takers }
        }
    }
    private var dragTakers: Set<String> = []
    @ObservationIgnored public var onReport: (String, SpotRun.Report) -> Void = { _, _ in }
    @ObservationIgnored public var partsArrival: (_ id: String, _ movesLayout: Bool, _ bring: () -> Void) -> Void = { _, _, bring in bring() }
    @ObservationIgnored public let opening: SheetOpening
    public nonisolated static let showLimit: TimeInterval = 10
    public nonisolated static let runLimit: TimeInterval = 60
    public let showLimit: TimeInterval
    public let runLimit: TimeInterval
    let attachLimit: TimeInterval
    let inlineIdle: TimeInterval
    let frameWait: DispatchTimeInterval
    public nonisolated let usage: StatsLog
    public nonisolated let callers: SpotCallers
    public nonisolated let media = LiveMediaShelf()
    @ObservationIgnored let clock: RunClock
    @ObservationIgnored public var fetch = Fetch()
    @ObservationIgnored var timelineReader: (@MainActor () -> Void)?
    @ObservationIgnored private(set) lazy var remoteSpotSession = fetch.session()
    public nonisolated let cache: SpotCache
    @ObservationIgnored let stopPause: TimeInterval
    @ObservationIgnored let clipboardPause: Duration
    @ObservationIgnored var source: (any MacEvents)?
    @ObservationIgnored var macWatch: MacWatch?
    @ObservationIgnored var clipboardWatch: Task<Void, Never>?
    @ObservationIgnored private(set) lazy var copyWatch = CopyWatch(now: clock.now, count: { [weak self] in self?.source?.clipboardCount }, app: { [weak self] in self?.isPanelOpen == true ? nil : self?.source?.frontApp.flatMap { $0.id == Bundle.main.bundleIdentifier ? nil : $0 } })
    @ObservationIgnored private(set) lazy var clipboardLoans = ClipboardLoans(watch: copyWatch, clock: clock)
    @ObservationIgnored var isAway = false
    @ObservationIgnored var loadWatch: Task<Void, Never>?
    @ObservationIgnored let loadPause: Duration
    @ObservationIgnored var loadSeen: (sample: LoadSample, at: Date)?
    @ObservationIgnored private(set) var hasQuit = false
    @ObservationIgnored private let recent: (String) -> [String]
    @ObservationIgnored private let prepare: ([SpotItem], [String]) async -> Void
    @ObservationIgnored private var order: [String] = []

    @ObservationIgnored private var panel: Set<String> = []
    @ObservationIgnored private(set) var menuBar: Set<String> = []
    @ObservationIgnored private(set) var desktop: Set<String> = []
    public internal(set) var desktopInSight: Set<String> = []
    public private(set) var menuBarMarks: [(id: String, mark: MenuBarMark)] = []
    public private(set) var previewedMark: String?
    @ObservationIgnored public private(set) var acts: [(id: String, call: ScriptCall)] = []
    public private(set) var runningSummary: String?
    public private(set) var runningSpot: String?
    @ObservationIgnored let clockWatch: DueWatch
    @ObservationIgnored var timers: SpotTimers
    @ObservationIgnored private(set) var off: Set<String> = []
    @ObservationIgnored let timeline: Timeline
    @ObservationIgnored let timelineWatch: DueWatch
    @ObservationIgnored var timelineUse: Date?
    @ObservationIgnored let timerWatch: DueWatch
    @ObservationIgnored var schedule: SpotSchedule
    @ObservationIgnored let scheduleWatch: DueWatch
    @ObservationIgnored var unreviewed: Set<String> = []
    @ObservationIgnored var scheduleAsks: Set<String> = []
    @ObservationIgnored var heldAsks: Set<String> = []
    @ObservationIgnored var sleepWatch: SleepWatch?
    @ObservationIgnored let sleepLook: DueWatch
    @ObservationIgnored let sleepLimit: DueWatch
    @ObservationIgnored var sleepHold: SleepHold?
    @ObservationIgnored var joinAsks: Set<String> = []
    @ObservationIgnored var onJoin: (Spot, Spot) -> Void = { _, _ in }
    @ObservationIgnored public var onHeldRun: (String) -> Void = { _ in }
    @ObservationIgnored var onChannelChange: (ChannelChange) -> Void = { _ in }
    @ObservationIgnored var pushed = PushedRuns()
    @ObservationIgnored var runWaits: [String: Int] = [:]
    @ObservationIgnored var wanted: Set<String> = []
    @ObservationIgnored private var lastSearch: SearchQuery?
    @ObservationIgnored var meter = RunMeter()

    func search(of text: String) -> SearchQuery {
        if let lastSearch, lastSearch.text == text.trimmingCharacters(in: .whitespaces) { return lastSearch }
        meter.searchBuilds += 1
        let search = SearchQuery(text: text)
        lastSearch = search
        return search
    }
    @ObservationIgnored private(set) var processes: [ScriptProcess] = []
    @ObservationIgnored var jobs: [String: (process: ScriptProcess, stamp: FileStamp?, turn: Int)] = [:]
    @ObservationIgnored var turns: [String: Int] = [:]
    @ObservationIgnored var newestJobs: [String: Int] = [:]
    @ObservationIgnored var loaded: [String: (stamp: FileStamp?, script: InlineScript)] = [:]
    @ObservationIgnored private(set) var stamps: [String: FileStamp] = [:]
    @ObservationIgnored var searchRowsChange = 0
    @ObservationIgnored var standIn: ((Spot) -> ScriptMode)?
    @ObservationIgnored public var api: CommandAPI? {
        didSet {
            api?.system.onChange { [weak self] accesses in
                Task { @MainActor in
                    for access in MacAccess.allCases where accesses.contains(access) {
                        self?.raise(.named(EventName.accessChange, value: access.rawValue))
                    }
                }
            }
        }
    }
    @ObservationIgnored private let log: CallLog?
    @ObservationIgnored public var onCall: ((CallLog.Record) -> Void)?
    @ObservationIgnored var answerWaits: [(DispatchTime) -> Void]?
    @ObservationIgnored let environment: [String: String]
    @ObservationIgnored private(set) var settings: [String: [String: String]] = [:]
    @ObservationIgnored public var secrets: SecretStore?
    @ObservationIgnored var folderWatch: FolderWatch?

    public func take(settings values: [KeptSetting]) {
        var next: [String: [String: String]] = [:]
        for value in values { next[value.spot, default: [:]][value.key] = value.value }
        settings = next
        watchFolders()
        onChannelChange(.takers)
    }

    public init(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        showLimit: TimeInterval = SpotRuns.showLimit,
        runLimit: TimeInterval = SpotRuns.runLimit,
        attachLimit: TimeInterval = 3,
        opening: SheetOpening = SheetOpening(),
        clock: RunClock = RunClock(),
        stopPause: TimeInterval = 2,
        clipboardPause: Duration = .milliseconds(500),
        loadPause: Duration = .seconds(5),
        recent: @escaping (String) -> [String] = { _ in [] },
        prepare: @escaping ([SpotItem], [String]) async -> Void = { _, _ in },
        inlineIdle: TimeInterval = 30,
        frameWait: DispatchTimeInterval = .milliseconds(2),
        log: CallLog? = nil,
        stats: URL? = nil,
        timers: URL? = nil,
        schedule: URL? = nil,
        callers: SpotCallers = SpotCallers(),
        cache: SpotCache? = nil,
        timeline: URL? = nil,
        timelineKey: TimelineKey? = nil,
        timelineLock: TimeInterval? = nil
    ) {
        self.environment = environment
        self.cache = cache ?? .standard(environment: environment)
        self.timeline = Timeline(folder: timeline ?? FileManager.default.temporaryDirectory.appendingPathComponent("openspot-timeline-\(UUID().uuidString)", isDirectory: true), key: timelineKey, lockAfter: timelineLock)
        self.callers = callers
        self.log = log
        usage = StatsLog(folder: stats, at: clock.now(), now: clock.now)
        self.timers = SpotTimers(file: timers)
        self.schedule = SpotSchedule(file: schedule)
        self.inlineIdle = inlineIdle
        self.frameWait = frameWait
        self.showLimit = showLimit
        self.runLimit = runLimit
        self.attachLimit = attachLimit
        self.opening = opening
        self.clock = clock
        clockWatch = DueWatch(clock: clock)
        timelineWatch = DueWatch(clock: clock)
        timerWatch = DueWatch(clock: clock, leeway: .seconds(1))
        scheduleWatch = DueWatch(clock: clock, leeway: .seconds(1))
        sleepLook = DueWatch(clock: clock, leeway: .milliseconds(50))
        sleepLimit = DueWatch(clock: clock, leeway: .milliseconds(50))
        self.stopPause = stopPause
        self.clipboardPause = clipboardPause
        self.loadPause = loadPause
        self.recent = recent
        self.prepare = prepare
    }

    nonisolated deinit {}

    public func take(_ scan: ScanResult, menuBar: Set<String> = [], desktop: Set<String> = [], stamps: [String: FileStamp] = [:], unreviewed: Set<String> = [], off: Set<String> = []) {
        let scripts = scan.scripts
        self.unreviewed = unreviewed
        self.stamps = stamps
        for (id, kept) in loaded where kept.stamp != stamps[id] { dropScript(of: id) }
        self.menuBar = menuBar
        self.desktop = desktop
        desktopShows(desktopInSight)
        order = scripts.map(\.id)
        for (id, job) in jobs where job.stamp != stamps[id] || !order.contains(id) { job.process.endJob() }
        let owners = Dictionary(scan.spots.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (id, run) in byID where !order.contains(id) {
            if let owner = OwnedSheet.owner(of: id), owner.sheet == .edit, owners[owner.spot] != nil, editor != nil { continue }
            if off.contains(id) { run.stopCalls() }
            drop(run)
        }
        let isOffChanged = off != self.off
        let turnedOn = self.off.subtracting(off)
        self.off = off
        scripts.forEach { run(for: $0).scanned(stamps[$0.id]) }
        showMarks()
        showActs()
        usage.take(views: scripts)
        media.take(views: scripts)
        usage.take(versions: stamps.mapValues(\.version))
        updateClock()
        runSchedule()
        watchFolders()
        onChannelChange(.takers)
        showSearchRows()
        if isOffChanged { scheduleTimers() }
        for run in scripts.map(run(for:)) where turnedOn.contains(run.spot.id) && run.spot.startsInMenuBar && menuBar.contains(run.spot.id) { run.show(need: .change, tells: false) }
    }

    func restart(_ ids: Set<String>) {
        for (id, run) in byID where ids.contains(id) {
            run.stopCalls()
            jobs[id]?.process.endJob()
            drop(run)
            dropScript(of: id)
            cache.remove(of: id)
            self.run(for: run.spot).scanned(stamps[id])
        }
        showMarks()
        showActs()
        updateClock()
    }

    private func drop(_ run: SpotRun) {
        let id = run.spot.id
        byID[id] = nil
        turns[id] = nil
        newestJobs[id] = nil
        if run.isOpen { onReport(id, .closed) }
        hung.remove(id)
        if floating.remove(id) != nil { onReport(id, .landed) }
        run.close()
        run.endWaitToasts()
        run.stopShows()
        timeline.drop(reader: id)
    }

    public func run(for spot: Spot) -> SpotRun {
        if let run = byID[spot.id] {
            run.update(spot)
            return run
        }
        let id = spot.id
        let run = SpotRun(spot: spot, runs: self, recent: recent(id), prepare: prepare)
        run.onReport = { [weak self] in self?.onReport(id, $0) }
        run.partsArrival = { [weak self] movesLayout, bring in
            guard let self else { return bring() }
            partsArrival(id, movesLayout, bring)
        }
        byID[id] = run
        return run
    }

    public var editsSpots: Bool {
        editor != nil
    }

    var editor: Spot? {
        byID.values.lazy.map(\.spot).first { $0.editsSpots && $0.isBuiltIn }
    }

    @discardableResult
    public func editSheet(of spot: Spot, isOwn: Bool) -> SpotRun? {
        editor?.editSheet(of: spot, isOwn: isOwn).map(run(for:))
    }

    func willOpen(_ run: SpotRun) {
        let id = run.spot.id
        if let open = openID, open != id { byID[open]?.close() }
        for other in byID.values where other !== run { other.dropParked() }
        openID = id
    }

    func didClose(_ run: SpotRun) {
        if openID == run.spot.id { openID = nil }
        run.take(subject: nil)
        let id = run.spot.id
        if pushed.isWaiting(for: id) { Task { [weak self] in self?.settlePushed(of: id) } }
    }

    public func float(_ id: String, isHung: Bool = false) {
        guard let run = byID[id], floating.insert(id).inserted else { return }
        if isHung { hung.insert(id) }
        run.floated()
        run.showPlace()
    }

    public func land(_ id: String) {
        guard floating.remove(id) != nil else { return }
        hung.remove(id)
        byID[id]?.showPlace()
        byID[id]?.leftPlace()
        updateClock()
        if pushed.isWaiting(for: id) { settlePushed(of: id) }
    }

    public func take(appearance: Style.Variant) {
        guard appearance != self.appearance else { return }
        self.appearance = appearance
        for run in byID.values { run.showPlace() }
    }

    func variants(of id: String) -> Set<Style.Variant> {
        hung.contains(id) ? [.sheet, .menubarSheet, appearance] : [.sheet, appearance]
    }

    func hangsEmpty(_ id: String) -> Bool {
        guard hung.contains(id), floating.contains(id), let run = byID[id], let panel = run.panel else { return false }
        return panel.tree.isWritten && !run.list.holdsItems && panel.tree.shown(in: panel.variants).isEmpty
    }

    public func closeOpen() {
        openID.flatMap { byID[$0] }?.close()
        byID.values.forEach { $0.dropParked() }
    }

    func sheet(for start: SpotStart) -> String? {
        byID.values.lazy.map(\.spot).first { $0.starts == start && $0.isBuiltIn }?.id
    }

    public var isShowing: Bool {
        byID.values.contains(where: \.isShowing)
    }

    public func panelClosed(keepsAnswers: Bool = false) {
        isPanelOpen = false
        isPanelClosing = false
        byID.values.forEach { $0.leftPlace(keepsAnswer: keepsAnswers) }
        byID.values.filter { $0.spot.isOnlyAttachment }.forEach { $0.stopShows() }
        updateClock()
    }

    public func quit() {
        hasQuit = true
        clipboardLoans.endAll()
        clockWatch.stop()
        timerWatch.stop()
        scheduleWatch.stop()
        stopSleepWatch()
        watchFolders()
        timelineWatch.stop()
        pushed.endAll()
        clipboardWatch?.cancel()
        clipboardWatch = nil
        loadWatch?.cancel()
        loadWatch = nil
        opening.end()
        let live = processes.filter(\.needsFinish)
        byID.values.forEach { $0.prepareToQuit() }
        live.forEach { $0.leave() }
        let deadline = Date().addingTimeInterval(stopPause)
        live.forEach { $0.finish(by: deadline) }
        loaded.keys.forEach { dropScript(of: $0) }
        usage.flush()
    }

    func preview(mark id: String?) {
        guard id != previewedMark else { return }
        previewedMark = id
        showMarks()
    }

    func showMarks(of id: String? = nil) {
        if let id, !isInMenuBar(id) { return }
        let marks: [(id: String, mark: MenuBarMark)] = order.compactMap { id in
            guard let run = byID[id], isInMenuBar(id) else { return nil }
            guard run.reading.hasBar else { return run.spot.startsInMenuBar && id != previewedMark ? nil : (id, MenuBarMark(icon: run.spot.symbol, name: run.spot.name)) }
            return MenuBarMark(reading: run.reading).map { (id, $0) }
        }
        guard !marks.elementsEqual(menuBarMarks, by: { $0.id == $1.id && $0.mark == $1.mark }) else { return }
        menuBarMarks = marks
    }

    private func isInMenuBar(_ id: String) -> Bool {
        menuBar.contains(id) || id == previewedMark
    }

    func showActs() {
        let next = order.flatMap { id in (byID[id]?.acts ?? []).map { (id: id, call: $0) } }.sorted { $0.call.started < $1.call.started }
        if !next.elementsEqual(acts, by: { $0.id == $1.id && $0.call === $1.call }) { acts = next }
        showRunning()
    }

    var openWork: [String: OpenWork] {
        byID.compactMapValues(\.openWork)
    }

    func showRunning() {
        var seen = Set<String>()
        let running = (acts.map(\.id) + order.filter { byID[$0]?.isOn == true }).filter { seen.insert($0).inserted }
        let name = running.first.map { byID[$0]?.spot.name ?? $0 }
        let summary = name.map { running.count > 1 ? "\(running.count) running. \($0) is the oldest" : "\($0) is running" }
        if summary != runningSummary { runningSummary = summary }
        if running.first != runningSpot { runningSpot = running.first }
    }

    public func takesDrag(_ id: String) -> Bool {
        dragTakers.contains(id)
    }

    public func answer(of spot: Spot, _ handler: String, input: String? = nil, limit: TimeInterval? = nil, variables: [String: String] = [:]) async throws -> String {
        try await mode(of: spot).answer(of: spot, handler, input: input, limit: limit, variables: variables, in: self)
    }

    func isOnPanel(_ id: String) -> Bool {
        panel.contains(id)
    }

    func isInSight(_ run: SpotRun) -> Bool {
        run.isInView || isCardInSight(run.spot.id)
    }

    private func isCardInSight(_ id: String) -> Bool {
        isPanelOpen && isOnPanel(id) || desktopInSight.contains(id)
    }

    func wants(_ spot: Spot) -> Bool {
        if menuBar.contains(spot.id) || isCardInSight(spot.id) || spot.mode == .stay && spot.showsAtLaunch { return true }
        guard isPanelOpen else { return false }
        return spot.mode.stays && spot.answersSearch || spot.triggers.showsOnPanel
    }

    public func take(panel next: Set<String>) {
        guard next != panel else { return }
        panel = next
        guard isPanelOpen else { return }
        byID.values.forEach { $0.settleScript() }
        updateClock()
    }

    func intake(_ frame: String, of spot: Spot?) async -> Frame {
        let id = spot?.id
        let shown = id.flatMap { byID[$0] }.flatMap { $0.shownAnswer }.flatMap { $0.repeats(frame) ? $0.frame : nil }
        let lines = if let shown { shown } else { await Frame.reading(frame, of: spot) }
        if shown == nil, let id, !lines.unknownKeys.isEmpty { UnknownKeyLog.shared.tell(lines.unknownKeys, of: id, in: "a block") }
        guard let id, opening.moving == id else { return lines }
        byID[id]?.hear(lines)
        await opening.waitForMotion(of: id)
        byID[id]?.hear(nil)
        return lines
    }

    private static func isQuiet(_ event: ShowEvent?, _ end: ScriptCall.End) -> Bool {
        guard event?.isFrequent == true else { return false }
        if case .failed = end { return false }
        return true
    }

    func add(_ frame: String, to frames: inout [String]) {
        if let log { log.add(frame, to: &frames) } else if onCall != nil { frames.append(frame) }
    }

    func records(_ spot: Spot) -> Bool {
        (log != nil || onCall != nil) && !spot.reachesAccountKey
    }

    @discardableResult
    func record(_ spot: Spot, _ handler: String, input: String?, frames: [String], errors: Data, end: ScriptCall.End, event: ShowEvent?, started: Date, begin: Date, requestLine: String? = nil) -> CallLog.Record? {
        guard records(spot) else { return nil }
        let record = CallLog.Record(
            spot: spot.id,
            arguments: [handler],
            input: input,
            frames: frames,
            errors: errors,
            end: end,
            started: started,
            seconds: Date().timeIntervalSince(begin),
            requestLine: requestLine
        )
        onCall?(record)
        if let log, !Self.isQuiet(event, end) { log.write(record) }
        return record
    }

    func stay(_ spot: Spot, limit: TimeInterval?) -> (ScriptProcess, AsyncThrowingStream<String, Error>, SpotCaller) {
        let caller = callers.issue(for: spot)
        let script = ScriptProcess(spot: spot, sending: nil, limit: limit, stopPause: stopPause, settings: settings, base: environment, clock: clock)
        track(script, of: spot.id, caller: caller)
        let frames = script.start()
        keep(script)
        return (script, frames, caller)
    }

    func process(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables given: [String: String], call: OpenCall?) -> ScriptMode.Frames {
        let caller = callers.issue(for: spot, reason: reason, keepsFix: true)
        caller.attach(call, as: SpotCaller.Request(call, sending: message))
        let limit = self.limit(of: message.handler, in: spot, given: limit)
        let process = ScriptProcess(spot: spot, sending: message, limit: limit.seconds, until: limit.span, stopPause: stopPause, variables: variables(of: spot, given: given), settings: settings, base: environment, clock: clock)
        track(process, of: spot.id, caller: caller)
        process.fix = { caller.takeFix() }
        let stream = process.start()
        keep(process)
        return (stream, { process.stop() }, process)
    }

    func limit(of handler: String, in spot: Spot, given: TimeInterval? = nil) -> RunLimit.Rule {
        given.map { RunLimit.Rule(seconds: $0, span: .firstFrame) } ?? spot.limit(of: handler, show: showLimit, run: runLimit)
    }

    func variables(of spot: Spot, given: [String: String]) -> [String: String] {
        given.merging(editing(spot)) { given, _ in given }.filter { spot.isBuiltIn || !ScriptProcess.appVariables.contains($0.key) }
    }

    private func editing(_ spot: Spot) -> [String: String] {
        guard let owner = OwnedSheet.owner(of: spot.id), owner.sheet == .edit else { return [:] }
        var variables = ["OPENSPOT_EDIT": owner.spot]
        variables["OPENSPOT_EDIT_FILE"] = spot.editedFile?.path
        variables["OPENSPOT_EDIT_FAILURE"] = byID[owner.spot].flatMap { $0.spot.fault?.faults.joined(separator: "\n") ?? $0.failure }
        return variables
    }

    func answered(by work: @escaping @Sendable () async throws -> String) -> (stream: AsyncThrowingStream<String, Error>, halt: () -> Void) {
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: String.self)
        let task = Task {
            do {
                let text = try await work()
                if !text.isEmpty { continuation.yield(text) }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        return (stream, {
            task.cancel()
            continuation.finish()
        })
    }

    func used(_ call: SpotUseCall, by caller: Spot) {
        usage.used(call, by: caller, at: clock.now())
    }

    func refused(_ refusal: UseRefusal) {
        guard usage.refused(refusal, at: clock.now()) else { return }
        onReport(refusal.spot, .toast(ToastNote(words: refusal.toast, fix: refusal.fix)))
    }

    private func track(_ process: ScriptProcess, of spot: String, caller: SpotCaller) {
        usage.track(process, of: spot)
        callers.attach(process, to: caller)
        let stamp = stamps[spot]
        let turn = (turns[spot] ?? 0) + 1
        turns[spot] = turn
        process.onLateFrame { [weak self] frame in
            Task { @MainActor in await self?.took(late: frame, of: spot, stamp: stamp, turn: turn) }
        }
        process.onJob { [weak self, weak process] in
            Task { @MainActor in if let process { self?.took(job: process, of: spot, stamp: stamp, turn: turn) } }
        }
        process.onGroupEnd { [weak self, weak process] in
            Task { @MainActor in if let process { self?.ended(job: process, of: spot) } }
        }
    }

    private func keep(_ process: ScriptProcess) {
        dropFinished()
        processes.append(process)
    }


    func dropFinished() {
        processes.removeAll { !$0.needsFinish }
    }
}
