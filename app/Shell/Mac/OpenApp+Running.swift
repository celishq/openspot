import AppKit
import OpenspotCore

extension OpenApp {
    init?(_ app: NSRunningApplication) {
        guard app.activationPolicy == .regular, app.processIdentifier != ProcessInfo.processInfo.processIdentifier, let id = app.bundleIdentifier ?? app.localizedName else { return nil }
        self.init(id: id, name: app.localizedName ?? id, pid: app.processIdentifier, path: app.bundleURL?.path, isHidden: app.isHidden)
    }

    static func running() -> [OpenApp] {
        NSWorkspace.shared.runningApplications.compactMap(OpenApp.init)
    }
}
