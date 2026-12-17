import ApplicationServices
import OpenspotCore

enum SpotOpenWindows {
    static func read(of app: String?) throws -> [MacWindow] {
        guard AXIsProcessTrusted() else {
            throw SpotError.failed(1, "Openspot cannot read your windows. Allow it in Accessibility.", fix: URL(string: SpotClipboard.accessibility)!)
        }
        guard SpotSession.readIsOpen() else { throw SpotError.fault("Openspot cannot read your windows while the screen is locked.") }
        let running = SpotOtherApp.all().filter { app == nil || $0.id == app }
        let system = Dictionary(grouping: SpotSystemWindow.readAll(), by: \.pid)
        guard let shown = SpotSpaces.readShown() else { throw spaceless }
        let past = SpotWindowWatch.past.withLock { $0 }
        let windows = try running.flatMap { app in
            let elsewhere = try (system[app.pid] ?? []).map(\.number).filter { number in
                guard let spaces = SpotSpaces.readSpaces(of: number) else { throw spaceless }
                return !spaces.isEmpty && spaces.isDisjoint(with: shown)
            }
            return WindowSight(app: app.id, isHidden: app.isHidden, seen: try seen(of: app), elsewhere: elsewhere).open(after: past)
        }
        guard SpotSession.readIsOpen(), SpotSpaces.readShown() == shown else { throw SpotError.fault("The screen changed while Openspot read your windows. Try again.") }
        return windows
    }

    private static let spaceless = SpotError.fault("Openspot cannot tell which windows are on another Space.")

    private static func seen(of app: SpotOtherApp) throws -> [WindowSight.Seen] {
        let (windows, error) = SpotWindowElement.windows(of: SpotWindowElement.app(app.pid))
        guard error == .success || kill(app.pid, 0) != 0 else { throw SpotError.fault("Openspot cannot read the windows of \(app.name).") }
        return windows.compactMap { window in
            guard let number = window.readNumber() else { return nil }
            return WindowSight.Seen(id: number, title: window.read(kAXTitleAttribute), isMinimized: window.read(kAXMinimizedAttribute) ?? false, kind: window.readKind())
        }
    }
}
