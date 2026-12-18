import ApplicationServices
import OpenspotCore
import Synchronization

final class SpotWindows: MacWindows {
    private let watched = Mutex<SpotWindowWatch?>(nil)

    var isWatched: Bool {
        watched.withLock { $0 != nil }
    }

    @MainActor
    func watch(_ heard: @escaping @MainActor @Sendable (AppSignal) -> Void) {
        guard AXIsProcessTrusted() else { return }
        let watch = SpotWindowWatch(heard: heard)
        watch.start()
        watched.withLock { $0 = watch }
    }

    @MainActor
    func stopWatch() {
        let watch = watched.withLock { kept in
            defer { kept = nil }
            return kept
        }
        watch?.stop()
    }

    func frame() async throws -> WindowFrame {
        try await SpotBlocking.run { try SpotWindow.front().place }
    }

    func move(_ move: WindowMove) async throws {
        try await SpotBlocking.run { try SpotWindow.front().move(move) }
    }

    func list(of app: String?) async throws -> [MacWindow] {
        try await SpotBlocking.run { try self.read(of: app) }
    }

    private func read(of app: String?) throws -> [MacWindow] {
        guard AXIsProcessTrusted() else {
            throw SpotError.failed(1, "Openspot cannot read your windows. Allow it in Accessibility.", fix: URL(string: SpotClipboard.accessibility)!)
        }
        guard SpotSession.readIsOpen() else { throw SpotError.fault("Openspot cannot read your windows while the screen is locked.") }
        let running = SpotDockApp.all().filter { app == nil || $0.id == app }
        let system = Dictionary(grouping: SpotSystemWindow.readAll().filter(\.isNormal), by: \.pid)
        guard let shown = SpotSpaces.readShown() else { throw Self.spaceless }
        let open = watched.withLock { $0?.open.withLock { $0 } } ?? OpenWindows()
        let windows = try running.flatMap { app in
            let elsewhere = try (system[app.pid] ?? []).map(\.number).filter { number in
                guard let spaces = SpotSpaces.readSpaces(of: number) else { throw Self.spaceless }
                return !spaces.isEmpty && spaces.isDisjoint(with: shown)
            }
            return open.list(of: app.id, isHidden: app.isHidden, seen: try Self.seen(of: app), elsewhere: elsewhere)
        }
        guard SpotSession.readIsOpen(), SpotSpaces.readShown() == shown else { throw SpotError.fault("The screen changed while Openspot read your windows. Try again.") }
        return windows
    }

    private static let spaceless = SpotError.fault("Openspot cannot tell which windows are on another Space.")

    private static func seen(of app: SpotDockApp) throws -> [OpenWindows.Seen] {
        let (windows, error) = SpotWindowElement.windows(of: SpotWindowElement.app(app.pid))
        guard error == .success || kill(app.pid, 0) != 0 else { throw SpotError.fault("Openspot cannot read the windows of \(app.name).") }
        return windows.compactMap { window in
            guard let number = window.readNumber() else { return nil }
            return OpenWindows.Seen(id: number, title: window.read(kAXTitleAttribute), isMinimized: window.read(kAXMinimizedAttribute) ?? false, kind: window.readKind())
        }
    }
}
