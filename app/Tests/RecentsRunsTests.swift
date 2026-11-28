import XCTest
@testable import OpenspotCore

@MainActor
final class RecentsRunsTests: SpotRunsCase {
    func testRecentsListsTheFilesOfTheFoldersThatNewFilesWatches() async throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for id in ["recents", "new-files"] {
            try FileManager.default.copyItem(at: root.appendingPathComponent("spots/\(id).spot"), to: folder.appendingPathComponent("\(id).spot"))
        }
        let home = try temporaryFolder()
        let tools = home.appendingPathComponent("tools")
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        let helpers = home.appendingPathComponent("A.app/Contents/Helpers")
        try FileManager.default.createDirectory(at: helpers, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot"), to: helpers.appendingPathComponent("openspot"))
        try "#!/bin/sh\nexit 1\n".writeScript(to: tools.appendingPathComponent("defaults"))
        try "#!/bin/sh\nexit 0\n".writeScript(to: tools.appendingPathComponent("mdls"))
        let downloads = home.appendingPathComponent("Downloads")
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: downloads.appendingPathComponent("report.pdf").path, contents: Data())
        runs = runs(environment: ProcessInfo.processInfo.environment.merging(["HOME": home.path, "PATH": "\(helpers.path):\(tools.path):/usr/bin:/bin", "OPENSPOT_SH": root.appendingPathComponent("app/Shell/openspot.sh").path]) { _, new in new })
        takeCalls()

        _ = try scanned()
        let sheet = try XCTUnwrap(runs.sheets["recents"])

        sheet.open(onReady: {})

        try await wait("the list of the watched folders") { sheet.list.shown.map(\.title) == ["report.pdf"] }
    }
}
