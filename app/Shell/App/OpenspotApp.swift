import AppKit
import OpenspotCore
import os
import SwiftUI

@main
@MainActor
final class OpenspotApp: NSObject, NSApplicationDelegate, SpotsHost {
    static func main() {
        #if OPENSPOT_TOOLS
        let launch = LaunchSettings(arguments: Array(CommandLine.arguments.dropFirst()), valued: LaunchSettings.valued.merging(SpotMotionProbe.valued) { $1 }, switches: LaunchSettings.switches.merging(SpotMotionProbe.switches) { $1 })
        #else
        let launch = LaunchSettings(arguments: Array(CommandLine.arguments.dropFirst()))
        #endif
        launch.apply(keepsCallData: true)
        SearchPath.addInstalls()
        let environment = ProcessInfo.processInfo.environment
        if let call = CommandLineCall(arguments: launch.words, spot: environment[CallWords.spotVariable]) {
            SpotCommandLine.run(call, words: launch.words)
        }
        launch.apply(keepsCallData: false)
        let app = NSApplication.shared
        #if OPENSPOT_TOOLS
        SpotMotionProbe.takeAppearance()
        #endif
        let delegate = OpenspotApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private static let dragSourceFocusDelay: TimeInterval = 0.2
    private static let startWait: TimeInterval = 5

    private(set) var item: OpenspotItem?
    private(set) lazy var model = SpotsModel(host: self)
    private(set) var panel: SpotsPanel?
    let frame = NextFrame()
    var lastChange = Transaction()
    private(set) var toast: ToastPanel?
    private(set) lazy var keys = GlobalKeys(
        model: model, toggle: { [weak self] in self?.togglePanel() },
        fault: { [weak self] in self?.model.toast(.failure($0, fix: .settings(.general))) }, fix: { [weak self] in self?.model.toast(.failure($0, fix: $1.pane.map(Fix.url))) }
    )
    private(set) lazy var floats = FloatWindows(model: model)
    private(set) lazy var access = AccessWindows(model: model)
    private(set) lazy var desktop = DesktopWindows(model: model)
    private(set) lazy var unlock = AccountUnlock(fault: { [weak self] in self?.model.toast(.failure($0)) })
    private(set) var menuBar: SpotMenuBar?
    var hub: HubWindow?
    private var isChoosingFiles = false
    private var submenu: SpotSubmenuWindow?
    #if OPENSPOT_TOOLS
    private var motionProbe: SpotMotionProbe?
    private var memoryProbe: SpotMemoryProbe?
    #endif
    private var update: AppUpdate?
    private var spotsWatch: SpotsWatch?
    private var checks: SpotChecks?
    private var showListener: NSObjectProtocol?
    private var appearanceWatch: NSKeyValueObservation?
    private var commandSocket: CommandSocket?
    let mac = SpotMac()
    private var isLaunched = false
    private var showsAtLaunch = false
    private var openedAtLaunch: [URL] = []
    private var api: CommandAPI?
    private var startsAgain = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        toast = ToastPanel.make(toasts: model.toasts)
        model.toasts.voice = { PlayedChime($0).stop }
        let theme = ThemeFolder.standard(environment: model.files.environment, builtIn: mac.mac.theme).read()
        model.take(theme)
        appearanceWatch = NSApp.observe(\.effectiveAppearance, options: [.initial, .new]) { [weak self] app, _ in
            MainActor.assumeIsolated {
                let appearance: Style.Variant = app.effectiveAppearance.isDark ? .dark : .light
                self?.model.runs.take(appearance: appearance)
            }
        }
        if !theme.faults.isEmpty { model.toast(.failure(theme.faults.joined(separator: "\n"))) }
        let item = OpenspotItem(
            model: model, target: self, action: #selector(pressItem),
            onDragEnter: { [weak self] in self?.showPanelForDrag() }, onDrop: { [weak self] in self?.model.openInStore($0) }
        )
        self.item = item
        toast?.item = item
        toast?.front = { [weak self] in
            guard let self else { return nil }
            let app = NSWorkspace.shared.frontmostApplication
            return ScreenPlace.toastWindow(
                panel: model.isWarming ? nil : panel?.contentFrame,
                isPanelShown: model.isShown,
                isAppInFront: app == .current,
                front: { SpotFrontWindow.frame(of: app) }
            )
        }
        EditMenu.install()
        SpotKeyLayouts.start()
        panel = SpotsPanel.make(model: model)
        AppPresence.panel = panel
        menuBar = SpotMenuBar(model: model, openspotItem: item)
        #if OPENSPOT_TOOLS
        if let probe = SpotMemoryProbe(model: model, panel: panel) {
            memoryProbe = probe
            probe.run()
        } else if let panel, let probe = SpotMotionProbe(model: model, panel: panel) {
            motionProbe = probe
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { probe.run(show: panel.show) }
        }
        #endif
        let update = SparkleFeed.update { [model] in model.updateFound($0) }
        self.update = update
        var parts = mac.mac
        parts.apps = SpotApps(frontApp: { [weak self] in self?.frontApp })
        parts.reads = SpotReads()
        let api = CommandAPI(mac: parts, places: model.files, raise: { [model] event in
            await MainActor.run { model.runs.raise(event) }
        }, app: ModelApp(model: model, update: update), runs: model.runs)
        self.api = api
        model.runs.api = api
        PictureFile.sealed.withLock { $0 = model.runs.timelinePictures }
        model.runs.cache.listenForMemoryPressure()
        Task { await launch(update: update, api: api) }
    }

    private func launch(update: AppUpdate?, api: CommandAPI) async {
        await model.settleSetup()
        await model.reload()
        let oldRates = model.files.home.appendingPathComponent("Library/Caches/openspot/calc-rates.json")
        Task.detached(priority: .utility) { try? FileManager.default.removeItem(at: oldRates) }
        let config = ConfigFile.standard().url.deletingLastPathComponent()
        commandSocket = CommandSocket(folder: config, api: api)
        if commandSocket == nil {
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "openspot", category: "api")
                .error("Openspot cannot listen for openspot calls for \(config.path, privacy: .public), so spots that ask the app fail.")
        }
        let spots = model.folder.url
        checks = SpotChecks(places: model.files, runs: model.runs, command: SpotPrompt.command())
        spotsWatch = SpotsWatch(folder: spots, config: model.files.config.url) { [weak self] change in
            if change.reloads { Task { await self?.model.spotsChanged() } }
            self?.checks?.take(change.spots)
        }
        try? AgentNote(command: SpotPrompt.command()).write(in: spots)
        try? AgentAccess(places: model.files).renew()
        showListener = SpotShowLink.listen { [weak self] id in await self?.model.reveal(id) ?? false }
        let isFirstLaunch = await Self.isFirstLaunch(model.folder, config: model.files.config)
        model.runs.launched()
        startChannels()
        model.watchStore()
        Task { await model.claimHandle() }
        if isFirstLaunch {
            panel?.hold()
            self.update?.start()
            Task { await model.beginFirstLaunch() }
        } else {
            panel?.warm { [weak self] in self?.update?.start() }
        }
        isLaunched = true
        if showsAtLaunch { showWindow() }
        if !openedAtLaunch.isEmpty { take(openedAtLaunch) }
        model.runs.listen(to: mac)
        await model.resumeGrant()
    }

    private func startChannels() {
        do {
            try model.channels.start()
        } catch {
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "openspot", category: "channels").error("Openspot cannot read your channels: \(error.localizedDescription, privacy: .public)")
        }
    }

    @concurrent
    private nonisolated static func isFirstLaunch(_ folder: SpotsFolder, config: ConfigFile) async -> Bool {
        folder.isFirstLaunch(config: config)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if isLaunched {
            take(urls)
        } else {
            openedAtLaunch = urls
        }
    }

    private func take(_ urls: [URL]) {
        let files = urls.filter(\.isFileURL)
        if !files.isEmpty { model.openInStore(files) }
        for url in urls where !url.isFileURL {
            guard let link = DeepLink(url: url), let api else {
                model.toast(.failure("Openspot cannot open \(url.absoluteString)."))
                continue
            }
            Task {
                let answer = await link.follow(in: api, folder: model.files.home.path)
                guard answer.code != 0, !link.isInstall else { return }
                model.toast(.failure("Openspot cannot open \(url.absoluteString)."))
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        spotsWatch?.stop()
        checks?.stop()
        commandSocket?.close()
        model.quit()
        Displays(mac: SpotDisplays(), file: model.files.displays).restore()
        if startsAgain { Self.startAgain() }
    }

    func restart(after pause: TimeInterval) {
        startsAgain = true
        DispatchQueue.main.asyncAfter(deadline: .now() + pause) { NSApp.terminate(nil) }
    }

    private static func startAgain() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        let started = DispatchSemaphore(value: 0)
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in started.signal() }
        _ = started.wait(timeout: .now() + startWait)
    }

    @objc private func pressItem() {
        if let event = NSApp.currentEvent, OpenspotItem.asksMenu(event) {
            item?.openMenu(target: self, show: #selector(showWindow))
            return
        }
        if !model.openRunning() { togglePanel() }
    }

    @objc func togglePanel() {
        guard isLaunched else {
            showsAtLaunch.toggle()
            return
        }
        if raiseOverHub() { return }
        if model.isShown, !model.isWarming {
            panel?.hide()
        } else {
            showWindow()
        }
    }

    @objc func showWindow() {
        guard isLaunched else {
            showsAtLaunch = true
            return
        }
        guard let panel else { return }
        let front = recordFront()
        panel.place(over: front)
        panel.show()
    }

    func openSettings() {
        show()
        model.openSettings()
    }

    func raiseOverHub() -> Bool {
        guard model.isHubOpen else { return false }
        recordFront()
        return model.raisePanel()
    }

    @discardableResult
    func recordFront() -> NSRunningApplication? {
        let front = NSWorkspace.shared.frontmostApplication
        mac.front.show(over: front)
        return front
    }

    func present() {
        guard model.isWarming, let parts = model.openSheetID.flatMap({ model.runsByID[$0]?.panel }) else { return reveal() }
        Task { @MainActor [weak self] in
            await SpotViews.shared.loadViews(of: parts)
            await SpotPictureStore.shared.loadIcons(of: parts)
            self?.nextFrame { self?.reveal() }
        }
    }

    private func reveal() {
        showWindow()
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.dragSourceFocusDelay) { [weak self] in
            guard self?.model.holdsFocus == true else { return }
            self?.panel?.makeKeyAndOrderFront(nil)
            self?.model.holdFocusForDrop(false)
        }
    }

    func showPanelForDrag() {
        guard !model.isShown || model.isWarming else { return model.followDrag() }
        mac.front.show(over: nil)
        panel?.place(over: nil)
        panel?.showForDrag()
    }

    func showSubmenu(beside row: CGRect, of menu: ActionMenuFrame, in home: MenuHome) {
        guard let rows = model.menu?.submenu?.rows.count else { return }
        let window = submenu ?? SpotSubmenuWindow.make(model: model)
        submenu = window
        if home == .hub, let hub, let bounds = model.hub.pane.bounds {
            let content = hub.contentRect(forFrameRect: hub.frame)
            let origin = model.hub.pane.panelOrigin
            window.show(menu.submenuRect(beside: row, rows: rows, in: bounds), from: NSPoint(x: content.minX + origin.x, y: content.maxY - origin.y), over: hub)
        } else if home == .panel, let panel {
            let content = panel.contentFrame
            let area = panel.screen?.visibleFrame
            let bounds = area.map { CGRect(x: $0.minX - content.minX, y: content.maxY - $0.maxY, width: $0.width, height: $0.height) } ?? .infinite
            window.show(menu.submenuRect(beside: row, rows: rows, in: bounds), from: NSPoint(x: content.minX, y: content.maxY), over: panel)
        } else if case .float(let id) = home, let float = floats.frame(of: id), let owner = floats.menu {
            window.show(menu.submenuRect(beside: row, rows: rows, in: float.screenBounds), from: float.contentCorner, over: owner)
        }
    }

    var floatRoom: CGSize {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? .main
        return screen?.visibleFrame.size ?? SpotTokens.floatMinSize
    }

    func hideSubmenu() {
        submenu?.hide()
    }

    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool {
        panel?.hasRoomRight(of: sheet, for: width) ?? true
    }

    func reach(_ rect: CGRect?) {
        panel?.reach(rect)
    }

    func peekHeight(of peek: Peek) -> CGFloat? {
        peek.height
    }

    func readAhead(_ looks: [Peek.Look]) {
        let scale = panel?.backingScaleFactor ?? 2
        for look in looks {
            switch look {
            case .picture(let path): Task { _ = await SpotPictureStore.shared.fitted(SpotPictureStore.Key(path: path, changed: nil)) }
            case .video(let path): Task { _ = await SpotPictureStore.shared.image(SpotPictureStore.Key(path: path, changed: nil)) }
            case .file(let path): Task { _ = await SpotPeekThumbnails.shared.image(path, scale: scale) }
            default: break
            }
        }
    }

    func chooseFiles(for spot: Spot, then take: @escaping ([String]) -> Void) {
        let back = model.isShown && !model.isWarming ? mac.front.previous : NSWorkspace.shared.frontmostApplication
        choose({ await FileDialog.files(for: spot) }, after: { back?.activate() }, then: take)
    }

    func chooseFiles(_ pick: FilePick, then take: @escaping ([String]) -> Void) {
        let isOnPanel = model.isShown && !model.isWarming
        choose({ await FileDialog.files(of: pick) }, after: { [self] in if isOnPanel { showWindow() } }, then: take)
    }

    private func choose(_ ask: @escaping () async -> [URL], after: @escaping () -> Void, then take: @escaping ([String]) -> Void) {
        guard !isChoosingFiles else { return }
        if model.isShown { panel?.hide() }
        NSApp.activate(ignoringOtherApps: true)
        isChoosingFiles = true
        Task {
            let files = await ask()
            isChoosingFiles = false
            after()
            take(files.map(\.path))
        }
    }
}
