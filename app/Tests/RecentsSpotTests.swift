import XCTest
@testable import OpenspotCore

final class RecentsSpotTests: SampleSpotsCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    func testRecentsAttachesEachFileBornWithinItsSpanAndNoOther() throws {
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

        let said = try run("recents", ["show"], input: "setting.folders=\(downloads.path)\nsetting.folders=\(shots.path)\nsetting.within=120\n", home: home)

        XCTAssertEqual(said, "attachment add file=\(fresh.path) file=\(edge.path) title=2 new files\n")
    }

    func testRecentsAttachesNothingWhenNoFileIsNew() throws {
        let home = try temporaryFolder()
        let downloads = home.appendingPathComponent("Downloads")
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        let old = downloads.appendingPathComponent("old.zip")
        FileManager.default.createFile(atPath: old.path, contents: Data())
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -600)], ofItemAtPath: old.path)

        let said = try run("recents", ["show"], input: "setting.folders=\(downloads.path)\nsetting.within=120\n", home: home)

        XCTAssertEqual(said, "")
    }

    func testRecentsWatchesDownloadsDesktopAndTheCaptureFoldersUntilFoldersAreChosen() throws {
        let home = try temporaryFolder()
        let shots = home.appendingPathComponent("Shots")
        let videos = home.appendingPathComponent("Videos")
        try "#!/bin/sh\ncase \"$*\" in *location-screenrecording*) echo '\(videos.path)' ;; *) echo '~/Shots' ;; esac\n".writeScript(to: home.appendingPathComponent("tools/defaults"))
        let files = ["Downloads/a.zip", "Desktop/b.txt", "Shots/c.png", "Videos/d.mov", "Documents/e.md"].map { home.appendingPathComponent($0) }
        for (index, file) in files.enumerated() {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: file.path, contents: Data())
            try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -Double(index * 10))], ofItemAtPath: file.path)
        }

        let said = try run("recents", ["show"], input: "setting.within=120\n", home: home)

        XCTAssertEqual(said, "attachment add " + files.dropLast().map { "file=\($0.path)" }.joined(separator: " ") + " title=4 new files\n")
    }

    func testRecentsListsTheFilesOfTheWatchedFoldersByTheirLatestAddOpenOrChange() throws {
        let home = try temporaryFolder()
        let downloads = home.appendingPathComponent("Downloads")
        let desktop = home.appendingPathComponent("Desktop")
        let watched = "setting.folders=\(downloads.path)\nsetting.folders=\(desktop.path)\n"
        let ages: [(name: String, folder: URL, born: Double, changed: Double, used: Double?)] = [
            ("opened.txt", downloads, 3600, 3600, 70),
            ("added.png", desktop, 300, 300, nil),
            ("changed.md", downloads, 7200, 130, nil),
            ("gone.txt", downloads, 10, 10, nil),
            ("fresh.zip", downloads, 30, 30, nil),
            ("old.pdf", desktop, 864_000, 864_000, nil)
        ]
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.timeZone = TimeZone(identifier: "UTC")
        stamp.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        let line = { (age: Double?) in age.map { stamp.string(from: Date(timeIntervalSinceNow: -$0)) } ?? "" }
        var answers = ""
        for file in ages {
            try FileManager.default.createDirectory(at: file.folder, withIntermediateDirectories: true)
            let url = file.folder.appendingPathComponent(file.name)
            FileManager.default.createFile(atPath: url.path, contents: Data())
            try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -file.born), .modificationDate: Date(timeIntervalSinceNow: -file.changed)], ofItemAtPath: url.path)
            answers += file.name == "gone.txt" ? "  */gone.txt) echo 'could not find it' >&2 ;;\n" : "  */\(file.name)) [ -z \"$sep\" ] || printf '\\0'; printf '%s' '\(line(file.used))'; sep=1 ;;\n"
        }
        FileManager.default.createFile(atPath: downloads.appendingPathComponent(".DS_Store").path, contents: Data())
        try "#!/bin/sh\nsep=\nfor file in \"$@\"; do\ncase \"$file\" in\n\(answers)esac\ndone\n".writeScript(to: home.appendingPathComponent("tools/mdls"))

        let all = try run("recents", ["show"], input: watched, home: home, output: true)
        let found = try run("recents", ["sheet.text"], input: "input.value=CHANGED\n" + watched, home: home, output: true)

        XCTAssertEqual(lines("title", in: all), ["Show in Finder", "Copy path", "gone.txt", "fresh.zip", "opened.txt", "changed.md", "added.png", "old.pdf"])
        XCTAssertEqual(lines("detail", in: all), ["Added just now · ~/Downloads", "Added just now · ~/Downloads", "Opened 1 min ago · ~/Downloads", "Modified 2 min ago · ~/Downloads", "Added 5 min ago · ~/Desktop", "Added 10 d ago · ~/Desktop"])
        XCTAssertEqual(lines("shortcut", in: all), ["cmd+r", "cmd+shift+c"])
        XCTAssertEqual(lines("file", in: all).first, downloads.appendingPathComponent("gone.txt").path)
        XCTAssertEqual(lines("title", in: found), ["Show in Finder", "Copy path", "changed.md"])
    }

    func testRecentsPastesTheFileOfAChip() throws {
        let home = try temporaryFolder()

        let said = try run("recents", ["paste"], input: "input.file=/Users/you/Downloads/a b.pdf\n", home: home)

        XCTAssertEqual(said, "clipboard copy /Users/you/Downloads/a b.pdf\nclipboard paste\n")
    }

    func testRecentsPastesTheNewestCaptureOfTheWatchedFoldersThatIsNotHidden() throws {
        let home = try temporaryFolder()
        let images = home.appendingPathComponent("images")
        let videos = home.appendingPathComponent("videos")
        for made in [images, videos] {
            try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        }
        let image = images.appendingPathComponent("Screenshot.png")
        let video = videos.appendingPathComponent("Screen Recording.mov")
        let other = images.appendingPathComponent("notes.txt")
        let hidden = images.appendingPathComponent(".Screenshot.png")
        for capture in [image, video, hidden] {
            FileManager.default.createFile(atPath: capture.path, contents: Data())
            XCTAssertEqual(setxattr(capture.path, "com.apple.metadata:kMDItemScreenCaptureType", "selection", 9, 0, 0), 0)
        }
        FileManager.default.createFile(atPath: other.path, contents: Data())

        for (newest, older) in [(video, image), (image, video)] {
            try? FileManager.default.removeItem(at: home.appendingPathComponent("said"))
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -120)], ofItemAtPath: older.path)
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: newest.path)
            try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: other.path)
            try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: hidden.path)

            let said = try run("recents", ["paste-screenshot"], input: "setting.folders=\(images.path)\nsetting.folders=\(videos.path)\n", home: home)

            XCTAssertEqual(said, "clipboard copy \(newest.path)\nclipboard paste\n", newest.lastPathComponent)
        }
    }

    private func lines(_ key: String, in text: String) -> [String] {
        text.split(separator: "\n").filter { $0.hasPrefix("\(key)=") }.map { String($0.dropFirst(key.count + 1)) }
    }

    private func run(_ spot: String, _ arguments: [String], input: String, home: URL, output: Bool = false) throws -> String {
        let tools = home.appendingPathComponent("tools")
        let log = home.appendingPathComponent("said")
        try "#!/bin/sh\nprintf '%s\\n' \"$*\" >> '\(log.path)'\n".writeScript(to: tools.appendingPathComponent("openspot"))
        if !FileManager.default.fileExists(atPath: tools.appendingPathComponent("mdls").path) {
            try "#!/bin/sh\nexit 0\n".writeScript(to: tools.appendingPathComponent("mdls"))
        }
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
