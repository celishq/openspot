import XCTest
@testable import OpenspotCore

final class RecentsSpotTests: SampleSpotsCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    func testNewFilesAttachesEachFileBornWithinItsSpanAndNoOther() throws {
        let home = try temporaryFolder()
        let downloads = home.appendingPathComponent("Downloads")
        let shots = home.appendingPathComponent("Shots")
        for made in [downloads, shots] {
            try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        }
        let fresh = shots.appendingPathComponent("Screenshot.png")
        let edge = downloads.appendingPathComponent("report.pdf")
        let old = downloads.appendingPathComponent("old.zip")
        for file in [fresh, edge, old, downloads.appendingPathComponent(".hidden"), downloads.appendingPathComponent("movie.mov.crdownload"), downloads.appendingPathComponent("page.download")] {
            FileManager.default.createFile(atPath: file.path, contents: Data())
        }
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -100), .modificationDate: Date(timeIntervalSinceNow: -100)], ofItemAtPath: edge.path)
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -600), .modificationDate: Date(timeIntervalSinceNow: -600)], ofItemAtPath: old.path)

        let said = try run("new-files", ["show"], input: "input.event=panel.open\nsetting.folders=\(downloads.path)\nsetting.folders=\(shots.path)\nsetting.within=120\n", home: home)

        XCTAssertEqual(said, "attachment add file=\(fresh.path) file=\(edge.path) title=2 new files\n")
    }

    func testNewFilesAttachesNothingWhenNoFileIsNew() throws {
        let home = try temporaryFolder()
        let downloads = home.appendingPathComponent("Downloads")
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        let old = downloads.appendingPathComponent("old.zip")
        FileManager.default.createFile(atPath: old.path, contents: Data())
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -600)], ofItemAtPath: old.path)

        let said = try run("new-files", ["show"], input: "input.event=panel.open\nsetting.folders=\(downloads.path)\nsetting.within=120\n", home: home)

        XCTAssertEqual(said, "")
    }

    func testNewFilesWatchesDownloadsDesktopAndTheCaptureFoldersUntilFoldersAreChosen() throws {
        let home = try temporaryFolder()
        let shots = home.appendingPathComponent("Shots")
        let videos = home.appendingPathComponent("Videos")
        try "#!/bin/sh\ncase \"$*\" in *location-screenrecording*) echo '\(videos.path)' ;; *) echo '~/Shots' ;; esac\n".writeScript(to: home.appendingPathComponent("tools/defaults"))

        let printed = try run("new-files", ["folders"], input: "", home: home, output: true)

        XCTAssertEqual(printed, ["Downloads", "Desktop"].map { "out.folders=\(home.path)/\($0)\n" }.joined() + "out.folders=\(shots.path)\nout.folders=\(videos.path)\n")
    }

    private func run(_ spot: String, _ arguments: [String], input: String, home: URL, output: Bool = false) throws -> String {
        let tools = home.appendingPathComponent("tools")
        let log = home.appendingPathComponent("said")
        try "#!/bin/sh\nprintf '%s\\n' \"$*\" >> '\(log.path)'\n".writeScript(to: tools.appendingPathComponent("openspot"))
        let process = Process()
        let out = Pipe()
        let stdin = Pipe()
        process.executableURL = root.appendingPathComponent("spots").spotFile(spot)
        process.arguments = arguments
        process.environment = ["PATH": "\(tools.path):/usr/bin:/bin", "HOME": home.path, "OPENSPOT_DATA": home.path, "OPENSPOT_SH": root.appendingPathComponent("app/Shell/openspot.sh").path]
        process.standardInput = stdin
        process.standardOutput = out
        try process.run()
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try stdin.fileHandleForWriting.close()
        let printed = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, arguments.joined(separator: " "))
        return output ? printed : ((try? String(contentsOf: log, encoding: .utf8)) ?? "")
    }
}
