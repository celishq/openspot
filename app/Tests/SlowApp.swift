import Foundation
@testable import OpenspotCore

struct SlowApp: RunningApp {
    let folder: URL

    func configChanged(_ change: ConfigChange, to config: KeptConfig) async {}
    func offer(_ needed: [Spot], of spot: String) async {}
    func spotsChanged() async {}
    func status() async -> (calls: Int, isFirstLaunch: Bool) { (0, false) }
    func allows(_ reason: String) async -> Bool { false }
    func quit() async {}
    func forget() async {}
    func editTheme(of spot: String?, picture: URL?) async -> Bool { true }
    func apply(_ theme: Theme) async {}
    func open(_ page: FlowSheet) async -> Bool { true }
    func push(_ id: String, route: String?, title: String?, replace: Bool) async -> Bool { true }
    func pop(_ id: String, all: Bool) async -> Bool { true }
    func openSession(_ id: String) async -> Bool { true }
    func stepSession(by steps: Int) async -> Bool { true }
    func review(_ id: String) async -> Bool { true }
    func act(_ act: CardAct, on id: String) async -> Bool { true }
    func choose(for id: String) async -> Bool { true }
    func arrange(at tab: HubTab?) async {}
    func reveal(_ id: String) async -> Bool { true }
    func playground(at place: PlaygroundPlace?) async -> Bool { true }

    func changeSetting(_ key: String, of spot: String) async -> Bool {
        FileManager.default.createFile(atPath: folder.appendingPathComponent("started").path, contents: nil)
        defer { FileManager.default.createFile(atPath: folder.appendingPathComponent("ended").path, contents: nil) }
        do {
            try await Task.sleep(for: .seconds(30))
            FileManager.default.createFile(atPath: folder.appendingPathComponent("far").path, contents: nil)
        } catch {}
        return true
    }
}
