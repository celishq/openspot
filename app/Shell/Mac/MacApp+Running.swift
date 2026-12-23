import AppKit
import OpenspotCore

extension MacApp {
    init?(_ app: NSRunningApplication) {
        guard let id = app.bundleIdentifier ?? app.localizedName else { return nil }
        self.init(id: id, name: app.localizedName ?? id, pid: app.processIdentifier, path: app.bundleURL?.path, isHidden: app.isHidden)
    }

    static func front(_ app: NSRunningApplication) -> MacApp? {
        app.bundleIdentifier == nil ? nil : MacApp(app)
    }

    static func docked(_ app: NSRunningApplication) -> MacApp? {
        guard app.activationPolicy == .regular, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        return MacApp(app)
    }

    static func running() -> [MacApp] {
        NSWorkspace.shared.runningApplications.compactMap(docked)
    }
}
