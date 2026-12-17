import AppKit

struct SpotOtherApp: Equatable, Sendable {
    let pid: pid_t
    let id: String
    let name: String
    let isHidden: Bool

    init?(_ app: NSRunningApplication) {
        guard app.activationPolicy == .regular, app.processIdentifier != ProcessInfo.processInfo.processIdentifier, let id = app.bundleIdentifier ?? app.localizedName else { return nil }
        pid = app.processIdentifier
        self.id = id
        name = app.localizedName ?? id
        isHidden = app.isHidden
    }

    static func all() -> [SpotOtherApp] {
        NSWorkspace.shared.runningApplications.compactMap(SpotOtherApp.init)
    }
}
