import AppKit
import OpenspotCore
import Synchronization

final class SpotWindowWatch: @unchecked Sendable {
    let open = Mutex(OpenWindows())
    private let heard: @MainActor @Sendable (AppSignal) -> Void
    private let thread = SpotLoopThread(name: "openspot.windows")
    private var apps: [pid_t: SpotAppWindows] = [:]
    @MainActor private var observers: [(center: NotificationCenter, watch: NSObjectProtocol)] = []

    init(heard: @escaping @MainActor @Sendable (AppSignal) -> Void) {
        self.heard = heard
    }

    @MainActor
    func start() {
        thread.start()
        let workspace = NSWorkspace.shared.notificationCenter
        hear(workspace, NSWorkspace.didLaunchApplicationNotification) { watch, app in watch.launched(app) }
        hear(workspace, NSWorkspace.didTerminateApplicationNotification) { watch, app in watch.ended(app) }
        hear(workspace, NSWorkspace.activeSpaceDidChangeNotification) { watch, _ in watch.look() }
        hear(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { watch, _ in watch.look() }
        hear(DistributedNotificationCenter.default(), SpotSession.unlocked) { watch, _ in watch.look() }
        look()
    }

    @MainActor
    func stop() {
        observers.forEach { $0.center.removeObserver($0.watch) }
        observers = []
        thread.add { [self] in
            apps.values.forEach { $0.stop(tells: false) }
            apps = [:]
            thread.cancel()
        }
    }

    @MainActor
    private func hear(_ center: NotificationCenter, _ name: Notification.Name, _ act: @escaping @MainActor (SpotWindowWatch, NSRunningApplication?) -> Void) {
        let watch = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { if let self { act(self, app) } }
        }
        observers.append((center, watch))
    }

    @MainActor
    private func launched(_ app: NSRunningApplication?) {
        guard let app = app.flatMap(SpotDockApp.init) else { return }
        thread.add { [self] in follow(app, isNew: true) }
    }

    @MainActor
    private func ended(_ app: NSRunningApplication?) {
        guard let pid = app?.processIdentifier else { return }
        thread.add { [self] in apps.removeValue(forKey: pid)?.stop(tells: true) }
    }

    @MainActor
    private func look() {
        let running = SpotDockApp.all()
        thread.add { [self] in
            for app in running {
                if let kept = apps[app.pid] { kept.look() } else { follow(app, isNew: false) }
            }
            let present = Set(SpotSystemWindow.readAll().map(\.number))
            open.withLock { $0.keep(only: present) }
        }
    }

    private func follow(_ app: SpotDockApp, isNew: Bool) {
        guard apps[app.pid] == nil else { return }
        let windows = SpotAppWindows(pid: app.pid, app: app.id) { [weak self] in self?.take($0) }
        apps[app.pid] = windows
        windows.start(isNew: isNew)
    }

    private func take(_ change: WindowChange) {
        guard let signal = open.withLock({ $0.take(change) }) else { return }
        Task { @MainActor [heard] in heard(signal) }
    }
}
