import AppKit
import OpenspotCore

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

    static func quit(_ id: String) throws {
        let refused = all().filter { $0.id == id }.first { app in
            NSRunningApplication(processIdentifier: app.pid).map { !$0.terminate() && !$0.isTerminated } ?? false
        }
        if let refused { throw SpotError.fault("Openspot cannot ask \(refused.name) to quit.") }
    }
}
