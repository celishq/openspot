import AppKit
import OpenspotCore

struct SpotApps: MacApps {
    let frontApp: @MainActor @Sendable () -> MacApp?

    func list() -> [MacApp] {
        MacApp.running()
    }

    func front() async -> MacApp? {
        await MainActor.run { frontApp() }
    }

    func name(of id: String) -> String? {
        place(of: id).map { (FileManager.default.displayName(atPath: $0) as NSString).deletingPathExtension }
    }

    func place(of id: String) -> String? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?.path
    }

    func quit(_ id: String) throws {
        let refused = list().filter { $0.id == id }.first { app in
            NSRunningApplication(processIdentifier: app.pid).map { !$0.terminate() && !$0.isTerminated } ?? false
        }
        if let refused { throw SpotError.fault("Openspot cannot ask \(refused.name) to quit.") }
    }
}
