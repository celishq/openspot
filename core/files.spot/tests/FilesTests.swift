import XCTest

final class FilesTests: XCTestCase {
    private let home = "/Users/you"
    private let now = Date(timeIntervalSince1970: 2_000_000_000)
    private let disk = FakeDisk()
    private let index = FakeIndex()
    private let programs = FakePrograms()
    private var captures: [String: String] = [:]

    func testAPanelOpenAddsEachFileThatCameWithinItsSpanAsAChipOfItsOwnForTheTimeItHasLeft() throws {
        disk.add("/Users/you/Shots/Screenshot.png", added: 10, before: now)
        disk.add("/Users/you/Downloads/report.pdf", added: 100, before: now)
        disk.add("/Users/you/Downloads/old.zip", added: 600, before: now)
        for hidden in [".hidden", "movie.mov.crdownload", "page.download"] {
            disk.add("/Users/you/Downloads/\(hidden)", added: 5, before: now)
        }

        let printed = try answer("show", "input.openspot.event=openspot.panel.open\nsetting.folders=/Users/you/Downloads\nsetting.folders=/Users/you/Shots\nsetting.within=120")

        XCTAssertEqual(printed, "")
        XCTAssertEqual(programs.said, ["openspot attachment add --for 20 file=/Users/you/Downloads/report.pdf", "openspot attachment add --for 110 file=/Users/you/Shots/Screenshot.png"])
    }

    func testAPanelOpenAddsMoreNewFilesThanTheChipsShowAsOneChipForTheTimeTheNewestHasLeft() throws {
        for second in 1...7 { disk.add("/Users/you/Downloads/\(second).png", added: TimeInterval(second * 10), before: now) }

        _ = try answer("show", "input.openspot.event=openspot.panel.open\nsetting.folders=/Users/you/Downloads\nsetting.within=120")

        XCTAssertEqual(programs.said, ["openspot attachment add --for 110 " + (1...7).map { "file=/Users/you/Downloads/\($0).png" }.joined(separator: " ")])
    }

    func testAChangeOfAWatchedFolderAddsItsNewFiles() throws {
        disk.add("/Users/you/Shots/Screenshot.png", added: 1, before: now)

        let printed = try answer("openspot.folder.change", "input.openspot.value=/Users/you/Shots\nsetting.folders=/Users/you/Shots\nsetting.within=2 minutes")

        XCTAssertEqual(printed, "")
        XCTAssertEqual(programs.said, ["openspot attachment add --for 119 file=/Users/you/Shots/Screenshot.png"])
    }

    func testAPanelOpenAddsNothingWhenNoFileIsNew() throws {
        disk.add("/Users/you/Downloads/old.zip", added: 600, before: now)

        _ = try answer("show", "input.openspot.event=openspot.panel.open\nsetting.folders=/Users/you/Downloads\nsetting.within=120")

        XCTAssertEqual(programs.said, [])
    }

    func testAPanelOpenBeforeTheFirstOpenOfFilesReadsNoFolder() throws {
        disk.add("/Users/you/Downloads/new.zip", added: 1, before: now)

        _ = try answer("show", "input.openspot.event=openspot.panel.open")

        XCTAssertEqual(programs.said, [])
        XCTAssertEqual(index.asked, [])
    }

    func testAPanelOpenBeforeTheFirstOpenKeepsTheCaptureFoldersOutsideTheGuardedOnesAndTheNextOffersTheirNewFiles() throws {
        captures = ["location-screenshot": "~/Shots/", "location-screenrecording": "~/Desktop/Recordings"]
        disk.add("/Users/you/Shots/Screenshot.png", added: 10, before: now)
        disk.add("/Users/you/Desktop/Recordings/Recording.mov", added: 10, before: now)
        disk.add("/Users/you/Downloads/new.zip", added: 1, before: now)

        _ = try answer("show", "input.openspot.event=openspot.panel.open")
        _ = try answer("show", "input.openspot.event=openspot.panel.open\nsetting.folders=/Users/you/Shots")

        XCTAssertEqual(programs.said, ["openspot setting set folders /Users/you/Shots", "openspot attachment add --for 110 file=/Users/you/Shots/Screenshot.png"])
    }

    func testAPanelOpenAfterTheFirstOpenWithNoFoldersOffersNothing() throws {
        captures = ["location-screenshot": "~/Shots/"]
        disk.add("/Users/you/Shots/Screenshot.png", added: 10, before: now)
        let data = try folder()
        FileManager.default.createFile(atPath: data.appendingPathComponent("opened").path, contents: Data())

        _ = try answer("show", "input.openspot.event=openspot.panel.open", data: data)

        XCTAssertEqual(programs.said, [])
    }

    func testTheFirstOpenKeepsDownloadsDesktopDocumentsAndTheCaptureFoldersAndASecondKeepsNothing() throws {
        captures = ["location-screenshot": "~/Shots/", "location-screenrecording": "~/Desktop/Videos"]
        let names = ["Downloads/a.zip", "Desktop/b.txt", "Shots/c.png", "Desktop/Videos/d.mov", "Documents/e.md"]
        for (order, name) in names.enumerated() {
            disk.add("/Users/you/\(name)", added: Double(order * 600), before: now)
        }
        let data = try folder()

        let first = try answer("show", "input.openspot.event=openspot.sheet.open\nsetting.folders=/Users/you/Shots", data: data)
        let again = try answer("show", "input.openspot.event=openspot.sheet.open", data: data)

        XCTAssertEqual(programs.said, ["openspot setting set folders /Users/you/Downloads\n/Users/you/Desktop\n/Users/you/Documents\n/Users/you/Shots\n/Users/you/Desktop/Videos"])
        XCTAssertEqual(lines("title", in: first), ["a.zip", "b.txt", "c.png", "d.mov", "e.md"])
        XCTAssertEqual(lines("title", in: again), ["Add a folder to search…"])
    }

    func testTheFirstOpenKeepsTheFoldersThatThePersonChose() throws {
        _ = try answer("show", "input.openspot.event=openspot.sheet.open\nsetting.folders=/Users/you/Work")

        XCTAssertEqual(programs.said, [])
    }

    func testASearchThatFindsNothingOffersToAddAFolderWhichJoinsTheOthers() throws {
        disk.add("/Users/you/Developer/report.md", added: 60, before: now)
        index.found = ["/Users/you/Developer/report.md"]
        let folders = "setting.folders=/Users/you/Downloads"

        let before = try answer("openspot.sheet.text", "input.openspot.value=report\n" + folders)
        _ = try answer("press", "input.openspot.item=add-folder\n" + folders)
        programs.picked = "/Users/you/Developer\n"
        _ = try answer("press", "input.openspot.item=add-folder\n" + folders)

        XCTAssertEqual(lines("title", in: before), ["Add a folder to search…"])
        XCTAssertEqual(programs.said, ["openspot folder pick", "openspot folder pick", "openspot setting set folders /Users/you/Downloads\n/Users/you/Developer"])
    }

    func testTheListOrdersFilesByTheirLatestAddOpenOrChangeAndSaysWhichOne() throws {
        disk.add("/Users/you/Downloads/opened.txt", added: 3600, before: now)
        disk.add("/Users/you/Desktop/added.png", added: 300, before: now)
        disk.add("/Users/you/Downloads/changed.md", added: 7200, modified: 130, before: now)
        disk.add("/Users/you/Downloads/fresh.zip", added: 30, before: now)
        disk.add("/Users/you/Desktop/old.pdf", added: 864_000, before: now)
        disk.add("/Users/you/Downloads/.DS_Store", added: 1, before: now)
        index.opens["/Users/you/Downloads/opened.txt"] = now.addingTimeInterval(-70)
        let watched = "setting.folders=/Users/you/Downloads\nsetting.folders=/Users/you/Desktop"

        let all = try answer("show", watched)

        XCTAssertEqual(lines("title", in: all), ["fresh.zip", "opened.txt", "changed.md", "added.png", "old.pdf"])
        XCTAssertEqual(lines("detail", in: all), ["Added just now · ~/Downloads", "Opened 1 min ago · ~/Downloads", "Modified 2 min ago · ~/Downloads", "Added 5 min ago · ~/Desktop", "Added 10 d ago · ~/Desktop"])
        XCTAssertEqual(lines("shortcut", in: all), [])
        XCTAssertEqual(lines("file", in: all).first, "/Users/you/Downloads/fresh.zip")
    }

    func testAnEmptyFieldAlsoListsTheFilesOpenedInsideTheFoldersAndNoOthers() throws {
        disk.add("/Users/you/Documents/plan.key", added: 86_400 * 30, before: now)
        disk.add("/Users/you/Downloads/a.zip", added: 3600, before: now)
        disk.add("/Users/you/Developer/main.swift", added: 60, before: now)
        index.recent = ["/Users/you/Documents/plan.key", "/Users/you/Downloads/a.zip", "/Users/you/Developer/main.swift"]
        index.opens["/Users/you/Documents/plan.key"] = now.addingTimeInterval(-120)

        let listed = try answer("show", "setting.folders=/Users/you/Downloads\nsetting.folders=/Users/you/Documents")

        XCTAssertEqual(lines("title", in: listed), ["plan.key", "a.zip"])
        XCTAssertEqual(lines("detail", in: listed), ["Opened 2 min ago · ~/Documents", "Added 1 h ago · ~/Downloads"])
    }

    func testASearchFindsWordStartsWithSpotlightAndRanksTheWholeNameFirst() throws {
        for (name, age) in [("Q3 Report.pdf", 60.0), ("Report Q3.pdf", 600), ("report.txt", 6000), ("Passport.pdf", 1)] {
            disk.add("/Users/you/Documents/\(name)", added: age, before: now)
        }
        let hidden = ["Library/Caches/report.txt", "Notes.app/Contents/report.txt", ".git/report"].map { "/Users/you/" + $0 }
        hidden.forEach { disk.add($0, added: 1, before: now) }
        index.found = ["Q3 Report.pdf", "Report Q3.pdf", "report.txt", "Passport.pdf"].map { "/Users/you/Documents/" + $0 } + hidden

        let listed = try answer("openspot.sheet.text", "input.openspot.value=Report\nsetting.folders=/Users/you/Documents")
        _ = try answer("openspot.sheet.text", "input.openspot.value=q3 \"rep*\nsetting.folders=/Users/you/Documents")

        XCTAssertEqual(lines("title", in: listed), ["report.txt", "Report Q3.pdf", "Q3 Report.pdf"])
        XCTAssertEqual(index.asked, [["report"], ["q3", "rep*"]])
    }

    func testASearchPutsTheFoldersThatAProjectIgnoresLastAndAFileThatThePersonOpenedInItsPlace() throws {
        let web = "/Users/you/Code/web"
        disk.repos = [web]
        disk.texts = [web + "/.gitignore": "# made\nbuild/\n/packages/*/out\nreport-draft.md\n!docs/build\n"]
        find(["build/report.html", "packages/a/out/report.js", "node_modules/x/report.js", "docs/build/report.md", "report-draft.md", "src/report.ts", "build/report-opened.pdf"].map { web + "/" + $0 })
        index.opens[web + "/build/report-opened.pdf"] = now

        let listed = try answer("openspot.sheet.text", "input.openspot.value=repo*\nsetting.folders=/Users/you/Code")

        let files = lines("file", in: listed).map { String($0.dropFirst(web.count + 1)) }
        XCTAssertEqual(Set(files.prefix(4)), ["docs/build/report.md", "report-draft.md", "src/report.ts", "build/report-opened.pdf"])
        XCTAssertEqual(Set(files.dropFirst(4)), ["build/report.html", "packages/a/out/report.js", "node_modules/x/report.js"])
    }

    func testAClutterFolderIsOneWithACacheMarkOrAnIgnoreFileOfItsOwnThatHoldsOnlyAStar() {
        let code = "/Users/you/Code"
        disk.caches = [code + "/rust/target"]
        disk.texts = [code + "/py/env/.gitignore": "*\n", code + "/dots/.gitignore": "/*\n!/bin\n", code + "/repo/.gitignore": "*\n"]
        disk.repos = [code + "/dots", code + "/repo"]
        let clutter = Clutter(disk: disk, roots: [code])

        XCTAssertTrue(clutter.holds(code + "/rust/target/debug/app"))
        XCTAssertTrue(clutter.holds(code + "/py/env/lib/site.py"))
        XCTAssertFalse(clutter.holds(code + "/py/main.py"))
        XCTAssertFalse(clutter.holds(code + "/dots/config/a"))
        XCTAssertFalse(clutter.holds(code + "/repo/a"))
    }

    func testARepoInsideAnIgnoredNameAndAFolderThatThePersonListedAreNoClutter() {
        disk.repos = ["/Users/you/Code/web", "/Users/you/Code/web/vendor/lib"]
        disk.texts = ["/Users/you/Code/web/.gitignore": "lib\nBuild\n"]

        XCTAssertFalse(Clutter(disk: disk, roots: ["/Users/you/Code"]).holds("/Users/you/Code/web/vendor/lib/a.c"))
        XCTAssertTrue(Clutter(disk: disk, roots: ["/Users/you/Code"]).holds("/Users/you/Code/web/build/a.o"))
        XCTAssertFalse(Clutter(disk: disk, roots: ["/Users/you/Code/web/build"]).holds("/Users/you/Code/web/build/a.o"))
    }

    func testAnIgnoreFileFitsFoldersAsGitDoes() {
        let ignore = Ignore("*.egg-info\n/dist\na/**/z\nlogs/**\nkeep [ab]\ntmp   \r\nout\n!sub/out\n\\!odd\n")
        let answers: [(String, Bool?)] = [
            ("x/my.egg-info", true), ("dist", true), ("x/dist", nil), ("a/z", true), ("a/b/c/z", true), ("logs", nil), ("logs/day", true),
            ("keep a", true), ("keep c", nil), ("tmp", true), ("out", true), ("sub/out", false), ("!odd", true),
        ]

        for (path, answer) in answers { XCTAssertEqual(ignore.answer(for: path.components(separatedBy: "/")), answer, path) }
    }

    func testASearchReadsPastTheMatchesInClutter() throws {
        find((0..<2000).map { "/Users/you/Code/web/node_modules/p\($0)/index.js" } + ["/Users/you/Code/web/index.html"])

        let listed = try answer("openspot.sheet.text", "input.openspot.value=index\nsetting.folders=/Users/you/Code")

        XCTAssertEqual(lines("title", in: listed).first, "index.html")
        XCTAssertEqual(lines("title", in: listed).count, 50)
    }

    func testTheRecentFilesLeaveOutClutterThatThePersonNeverOpened() throws {
        let web = "/Users/you/Code/web"
        for name in ["target", "readme.md"] { disk.add(web + "/" + name, added: 60, before: now) }
        disk.add(web + "/target/app", added: 60, before: now)
        disk.caches = [web + "/target"]

        XCTAssertEqual(lines("title", in: try answer("show", "setting.folders=" + web)), ["readme.md"])
        index.opens[web + "/target"] = now
        XCTAssertEqual(lines("title", in: try answer("show", "setting.folders=" + web)), ["target", "readme.md"])
    }

    func testTheDiskKnowsACacheByItsTagOrItsBackupMarkAndARepoByItsGit() throws {
        let place = try folder()
        let made = try ["tagged", "marked", "plain", "repo/.git"].map { name in
            let folder = place.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder.path
        }
        try "Signature: 8a477f597d28d172789f06886806bc55\n".write(toFile: made[0] + "/CACHEDIR.TAG", atomically: true, encoding: .utf8)
        XCTAssertEqual(setxattr(made[1], "com.apple.metadata:com_apple_backup_excludeItem", "x", 1, 0, 0), 0)

        XCTAssertEqual(made.prefix(3).map(MacDisk().isCache), [true, true, false])
        XCTAssertTrue(MacDisk().isRepo(place.path + "/repo"))
        XCTAssertFalse(MacDisk().isRepo(made[2]))
        XCTAssertTrue(MacDisk().isFolder(made[2]))
        XCTAssertFalse(MacDisk().isFolder(made[0] + "/CACHEDIR.TAG"))
    }

    private func find(_ paths: [String]) {
        paths.forEach { disk.add($0, added: 60, before: now) }
        index.found = paths
    }

    func testAStarOrAQuestionMarkInsideAWordStandsForTheLettersBetween() throws {
        let names = ["Invoice 2026.pdf", "invoice-march-2026.txt", "Invoice 2025.pdf", "My inv 2026.md", "draft-v1.key", "draft-v12.key"]
        names.forEach { disk.add("/Users/you/Documents/\($0)", added: 60, before: now) }
        index.found = names.map { "/Users/you/Documents/" + $0 }

        let starred = try answer("openspot.sheet.text", "input.openspot.value=inv*2026\nsetting.folders=/Users/you/Documents")
        let marked = try answer("openspot.sheet.text", "input.openspot.value=draft v?\nsetting.folders=/Users/you/Documents")

        XCTAssertEqual(Set(lines("title", in: starred)), ["Invoice 2026.pdf", "invoice-march-2026.txt", "My inv 2026.md"])
        XCTAssertEqual(lines("title", in: marked), ["draft-v1.key"])
        XCTAssertEqual(index.asked, [["inv*2026"], ["draft", "v*"]])
    }

    func testAQuotedPhraseFindsItsWordsInTheirOrder() throws {
        let names = ["Q3 Report.pdf", "q3-report final.txt", "Report Q3.pdf", "Q3 sales report.pdf"]
        names.forEach { disk.add("/Users/you/Documents/\($0)", added: 60, before: now) }
        index.found = names.map { "/Users/you/Documents/" + $0 }

        let listed = try answer("openspot.sheet.text", "input.openspot.value=\"q3 report\"\nsetting.folders=/Users/you/Documents")

        XCTAssertEqual(lines("title", in: listed), ["Q3 Report.pdf", "q3-report final.txt"])
        XCTAssertEqual(index.asked, [["q3 report"]])
    }

    func testASearchFindsNamesInAnyAlphabetWithNoAccents() throws {
        let names = ["Звіт за рік.pdf", "Café menu.pdf", "Notes.txt"]
        names.forEach { disk.add("/Users/you/Documents/\($0)", added: 60, before: now) }
        index.found = names.map { "/Users/you/Documents/" + $0 }

        let cyrillic = try answer("openspot.sheet.text", "input.openspot.value=звіт\nsetting.folders=/Users/you/Documents")
        let accented = try answer("openspot.sheet.text", "input.openspot.value=cafe\nsetting.folders=/Users/you/Documents")

        XCTAssertEqual(lines("title", in: cyrillic), ["Звіт за рік.pdf"])
        XCTAssertEqual(lines("title", in: accented), ["Café menu.pdf"])
    }

    func testFromKeepsTheFilesThatAnAppSaved() throws {
        let saved = ["chat.pdf": "Telegram", "photo.heic": "sharingd", "page.pdf": "com.apple.Safari.SandboxBroker.xpc", "sheet.pdf": "Safari"]
        for (name, app) in saved {
            disk.add("/Users/you/Downloads/\(name)", added: 60, before: now)
            disk.sources["/Users/you/Downloads/\(name)"] = app
        }
        disk.add("/Users/you/Downloads/made.txt", added: 60, before: now)
        disk.add("/Users/you/Downloads/Bank/elsewhere.pdf", added: 600, before: now)
        disk.sources["/Users/you/Downloads/Bank/elsewhere.pdf"] = "Safari"
        index.downloads = ["/Users/you/Downloads/Bank/elsewhere.pdf"]
        index.found = ["/Users/you/Downloads/chat.pdf", "/Users/you/Downloads/page.pdf"]
        let watched = "setting.folders=/Users/you/Downloads"

        let telegram = try answer("openspot.sheet.text", "input.openspot.value=from:telegram\n" + watched)
        let airdrop = try answer("openspot.sheet.text", "input.openspot.value=FROM:AirDrop\n" + watched)
        let safari = try answer("openspot.sheet.text", "input.openspot.value=from:safari\n" + watched)
        let named = try answer("openspot.sheet.text", "input.openspot.value=from:telegram pdf\n" + watched)

        XCTAssertEqual(lines("title", in: telegram), ["chat.pdf"])
        XCTAssertEqual(lines("title", in: airdrop), ["photo.heic"])
        XCTAssertEqual(Set(lines("title", in: safari)), ["page.pdf", "sheet.pdf", "elsewhere.pdf"])
        XCTAssertEqual(lines("title", in: named), ["chat.pdf"])
        XCTAssertEqual(index.asked, [["pdf"]])
    }

    func testTheDiskReadsTheAppThatSavedAFile() throws {
        let file = try folder().appendingPathComponent("chat.pdf")
        FileManager.default.createFile(atPath: file.path, contents: Data())
        let stamp = "0083;6650a1b2;Telegram;"
        XCTAssertEqual(setxattr(file.path, "com.apple.quarantine", stamp, stamp.utf8.count, 0, 0), 0)

        XCTAssertEqual(MacDisk().source(of: file.path), "Telegram")
        XCTAssertNil(MacDisk().source(of: file.deletingLastPathComponent().path))
    }

    func testASearchWithIndexingOffSaysSoAndSearchesTheWatchedFolders() throws {
        index.isIndexing = false
        disk.add("/Users/you/Downloads/Q3 Report.pdf", added: 60, before: now)
        disk.add("/Users/you/Downloads/Passport.pdf", added: 60, before: now)

        let listed = try answer("openspot.sheet.text", "input.openspot.value=rep\nsetting.folders=/Users/you/Downloads")

        XCTAssertEqual(lines("title", in: listed), ["Spotlight indexing is off", "Q3 Report.pdf"])
    }

    func testAFileMovedIntoAFolderIsAddedWhenItCameEvenWhenItWasMadeLongBefore() throws {
        let place = try folder()
        let inbox = place.appendingPathComponent("inbox")
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let made = place.appendingPathComponent("old.pdf")
        FileManager.default.createFile(atPath: made.path, contents: Data())
        let long = Date(timeIntervalSinceNow: -86_400 * 30)
        try FileManager.default.setAttributes([.creationDate: long, .modificationDate: long], ofItemAtPath: made.path)
        let moved = inbox.appendingPathComponent("old.pdf")
        try FileManager.default.moveItem(at: made, to: moved)

        let stamp = try XCTUnwrap(MacDisk().stamp(of: moved.path))

        XCTAssertEqual(MacDisk().children(of: inbox.path), [moved.path])
        XCTAssertLessThan(abs(stamp.added.timeIntervalSinceNow), 60)
        XCTAssertLessThan(stamp.modified, Date(timeIntervalSinceNow: -86_400))
    }

    func testACommandFindsItsProgramOnThePathGivesItsInputAndSaysWhetherItSucceeded() throws {
        let written = try folder().appendingPathComponent("written")

        let wrote = Command().run("sh", ["-c", "cat > '\(written.path)'"], input: "a\\b\nc")
        let failed = Command().run("sh", ["-c", "exit 3"], input: nil)

        XCTAssertTrue(wrote)
        XCTAssertFalse(failed)
        XCTAssertEqual(try String(contentsOf: written, encoding: .utf8), "a\\b\nc")
        XCTAssertEqual(Command.output(of: "echo", ["said"]), "said\n")
    }

    func testWhatACommandWritesToStderrStaysInTheStderrOfFiles() throws {
        let errors = try folder().appendingPathComponent("errors")
        FileManager.default.createFile(atPath: errors.path, contents: nil)
        let file = try FileHandle(forWritingTo: errors)
        let own = dup(2)
        dup2(file.fileDescriptor, 2)

        Command().run("sh", ["-c", "echo refused >&2; exit 4"], input: nil)
        _ = Command.output(of: "sh", ["-c", "echo quiet >&2"])

        dup2(own, 2)
        close(own)
        XCTAssertEqual(try String(contentsOf: errors, encoding: .utf8), "refused\n")
    }

    private func answer(_ word: String, _ text: String, data: URL? = nil) throws -> String {
        let data = try data ?? folder()
        let files = Files(disk: disk, index: index, programs: programs, home: home, data: data.path, now: now, capture: { self.captures[$0] })
        return files.answer(Call(word: word, text: text + "\n"))
    }

    private func folder() throws -> URL {
        let root = try XCTUnwrap(ProcessInfo.processInfo.environment["FILES_TESTS"], "Run these tests with tests/run.sh.")
        let folder = URL(fileURLWithPath: root, isDirectory: true).appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func lines(_ key: String, in text: String) -> [String] {
        text.split(separator: "\n").filter { $0.hasPrefix("\(key)=") }.map { String($0.dropFirst(key.count + 1)) }
    }
}
