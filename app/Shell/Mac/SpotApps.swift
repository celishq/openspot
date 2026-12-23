import AppKit
import OpenspotCore

struct SpotApps: MacApps {
    func list() -> [OpenApp] {
        OpenApp.running()
    }

    func quit(_ id: String) throws {
        let refused = list().filter { $0.id == id }.first { app in
            NSRunningApplication(processIdentifier: app.pid).map { !$0.terminate() && !$0.isTerminated } ?? false
        }
        if let refused { throw SpotError.fault("Openspot cannot ask \(refused.name) to quit.") }
    }
}
