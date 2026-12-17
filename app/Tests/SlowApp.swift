import Foundation
@testable import OpenspotCore

struct SlowApp: RunningApp {
    let folder: URL

    func configChanged(_ change: ConfigChange, to config: KeptConfig) async {}
    func spotsChanged() async {}
    func status() async -> (update: String?, calls: Int, isFirstLaunch: Bool) { (nil, 0, false) }
    func checkUpdate() async -> Bool { true }
    func installUpdate() async -> Bool { true }
    func allows(_ reason: String) async -> Bool { false }
    func quit() async {}
    func forget() async {}
    func wear(_ skin: Skin?) async {}
    func openSkins(_ picture: URL?) async -> Bool { true }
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
