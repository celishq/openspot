import XCTest
@testable import OpenspotCore

final class SpotPackageTests: XCTestCase {
    private var spots: URL!
    private var target: URL!

    override func setUpWithError() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-shared-\(UUID().uuidString)")
        spots = root.appendingPathComponent("spots")
        target = root.appendingPathComponent("target")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: spots.deletingLastPathComponent())
    }

    @discardableResult
    private func script(_ path: String, _ text: String = "#!/bin/sh\n", in folder: URL? = nil) throws -> URL {
        let url = (folder ?? spots).appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        try String.nameMain(url)
        return url
    }

    private func manifest(_ folder: String, _ text: String, in place: URL? = nil) throws {
        try plain("\(folder)/spot.toml", Data(text.utf8), in: place)
        let url = (place ?? spots).appendingPathComponent(folder)
        for name in try FileManager.default.contentsOfDirectory(atPath: url.path) { try String.nameMain(url.appendingPathComponent(name)) }
    }

    private func plain(_ path: String, _ data: Data, in place: URL? = nil) throws {
        let url = (place ?? spots).appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    private func sharing(_ id: String) throws -> SpotPackage {
        let folder = SpotsFolder(url: spots)
        let scan = try folder.scan()
        let command = try XCTUnwrap(scan.files.flatMap(\.spots).first { $0.id == id })
        return try SpotPackage(sharing: command, from: scan)
    }

    private func file(_ path: String, _ text: String = "#!/bin/sh\n", runs: Bool = true) -> SpotPackage.File {
        SpotPackage.File(path: path, isExecutable: runs, contents: Data(text.utf8))
    }

    private func assertRefused(_ files: [SpotPackage.File], says words: String, line: UInt = #line) {
        XCTAssertThrowsError(try SpotPackage(naming: files), line: line) { error in
            XCTAssertTrue((error as? SpotError)?.reason.contains(words) == true, "\(error)", line: line)
        }
    }

    private func sent(_ spot: SpotPackage) throws -> SpotPackage {
        let place = target.deletingLastPathComponent().appendingPathComponent("sent-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let zip = place.appendingPathComponent(spot.roots.first ?? "sent.spot")
        try spot.zip(to: zip)
        return try SpotPackage(contentsOf: zip)
    }

    func testAShareLeavesOutTheTestsOfTheSpot() throws {
        try script("weather.spot/weather.sh", "#!/bin/sh\necho\n")
        try manifest("weather.spot", "title = \"Weather\"\n")
        try script("weather.spot/tests/run.sh", "#!/bin/sh\nexit 1\n")
        try plain("weather.spot/tests/WeatherTests.swift", Data("import XCTest\n".utf8))
        try plain("weather.spot/more/tests/kept.txt", Data("kept".utf8))

        let scan = try SpotsFolder(url: spots).scan()
        let shared = try sharing("weather")

        XCTAssertEqual(scan.spots.map(\.id), ["weather"])
        XCTAssertEqual(scan.refused.map(\.file), [])
        XCTAssertEqual(shared.files.map(\.path).sorted(), ["weather.spot/more/tests/kept.txt", "weather.spot/spot.toml", "weather.spot/weather.sh"])
    }

    func testAScriptKeepsItsBytesAndItsExecutableMarkThroughTheZip() throws {
        let text = "#!/bin/sh\r\n# Weather é\n\tprintf '\\\\n'\n"
        try script("weather.spot/weather.sh", text)
        try plain("weather.spot/readme.md", Data("Shows the weather.\n".utf8))

        let read = try sent(sharing("weather"))

        XCTAssertEqual(read.files.map(\.path), ["weather.spot/readme.md", "weather.spot/spot.toml", "weather.spot/weather.sh"])
        XCTAssertEqual(read.files.last?.isExecutable, true)
        XCTAssertEqual(read.files.last?.text, text)
        XCTAssertEqual(read.roots, ["weather.spot"])
    }

    func testAScriptTravelsWithItsWholeSpotFolderButNotItsHiddenFiles() throws {
        try script("home.spot/home.sh")
        try manifest("home.spot", "title = \"Home\"\n")
        try plain("home.spot/lib/shared.sh", Data("shared code\n".utf8))
        try plain("home.spot/.env", Data("TOKEN=1\n".utf8))
        try script("other.spot/other.sh")

        let spot = try sharing("home")

        XCTAssertEqual(spot.files.map(\.path).sorted(), ["home.spot/home.sh", "home.spot/lib/shared.sh", "home.spot/spot.toml"])
        XCTAssertEqual(spot.files.first { $0.path == "home.spot/lib/shared.sh" }?.isExecutable, false)
    }

    func testASpotTravelsWithItsManifestAndLoadsWithItAtTheOtherEnd() throws {
        try script("weather.spot/weather.sh", "#!/bin/sh\necho 'text=t'\n")
        try manifest("weather.spot", "title = \"Weather\"\n\n\(TestSpot.sheet)\n")

        let read = try sent(sharing("weather"))
        try read.add(to: target)

        XCTAssertEqual(read.files.map(\.path), ["weather.spot/spot.toml", "weather.spot/weather.sh"])
        XCTAssertEqual(try SpotsFolder(url: target).scan().spots.map(\.name), ["Weather"])
    }

    func testAFileThatIsNotTextTravelsWhenItDoesNotRun() throws {
        try script("home.spot/home.sh")
        try manifest("home.spot", "title = \"Home\"\n")
        let picture = Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0xFF])
        try plain("home.spot/icon.png", picture)

        let read = try sent(sharing("home"))

        let icon = try XCTUnwrap(read.files.first { $0.path == "home.spot/icon.png" })
        XCTAssertEqual(icon.contents, picture)
        XCTAssertNil(icon.text)
    }

    func testACompiledProgramTravelsWithItsBytesAndStaysExecutable() throws {
        let program = spots.appendingPathComponent("tool.spot/tool")
        try FileManager.default.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: program)
        try "".naming(main: program.lastPathComponent).write(to: program.deletingLastPathComponent().appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)

        let read = try sent(sharing("tool"))
        try read.add(to: target)

        let added = target.appendingPathComponent("tool.spot/tool")
        XCTAssertEqual(try Data(contentsOf: added), try Data(contentsOf: program))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: added.path))
    }

    func testASpotOfTheAppDoesNotTravel() throws {
        let shipped = Spot(id: "openspot/spots", name: "Spots", url: spots).builtIn()

        XCTAssertThrowsError(try SpotPackage(sharing: shipped, from: ScanResult(files: [], refused: [])))
    }

    func testAFolderOverTheSizeLimitDoesNotTravel() throws {
        try script("home.spot/home.sh")
        try manifest("home.spot", "title = \"Home\"\n")
        try plain("home.spot/big.bin", Data(count: SpotPackage.shareLimit + 1))

        XCTAssertThrowsError(try sharing("home")) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This spot is over the 25 MB limit.")
        }
    }

    func testAFileThatIsNotAZipOfSpotFoldersSaysSo() throws {
        let text = target.appendingPathComponent("Weather.spot")
        try Data(#"{"format":1,"files":[]}"#.utf8).write(to: text)

        XCTAssertThrowsError(try SpotPackage(contentsOf: text)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This file is not a spot.")
        }
    }

    func testAZipWithItsFilesAtTheTopAndNoMainTakesTheNameOfItsFile() async throws {
        let loose = target.appendingPathComponent("loose")
        try script("weather.sh", in: loose)
        let zip = target.appendingPathComponent("Loose.spot")
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", loose.path, zip.path])

        XCTAssertEqual(try SpotPackage(contentsOf: zip).files.map(\.path), ["loose.spot/weather.sh"])
    }

    func testAZipWithItsFilesAtTheTopTakesItsFolderNameFromMainWhateverTheFileIsCalled() async throws {
        let loose = target.appendingPathComponent("loose")
        try script("zoom.sh", in: loose)
        try script("other.sh", in: loose)
        try plain("spot.toml", Data("main = \"zoom.sh\"\n".utf8), in: loose)
        try plain("releases.jsonl", Data("{}\n".utf8), in: loose)

        for name in ["Zoom (1).spot", "whatever.spot", "Zoom.spot"] {
            let zip = try await zipped(loose, as: name)

            XCTAssertEqual(try SpotPackage(contentsOf: zip).roots, ["zoom.spot"], name)
        }
    }

    func testAZipWithNoMainTakesItsFolderNameFromItsFileWithoutItsCopyMark() async throws {
        let loose = target.appendingPathComponent("loose")
        try script("zoom.swift", in: loose)
        try script("zoom.\(String(repeating: "a", count: 64)).program", in: loose)
        try plain("zoom.\(String(repeating: "b", count: 64)).view", Data("view".utf8), in: loose)
        try plain("releases.jsonl", Data("{}\n".utf8), in: loose)
        try plain("spot.toml", Data("title = \"Zoom\"\n".utf8), in: loose)

        let zip = try await zipped(loose, as: "Zoom (1).spot")

        XCTAssertEqual(try SpotPackage(contentsOf: zip).roots, ["zoom.spot"])
    }

    func testAZipWithNoMainCutsEachCopyMarkOfItsFileName() async throws {
        let loose = target.appendingPathComponent("loose")
        try script("one.sh", in: loose)
        try script("two.sh", in: loose)

        for name in ["Weather (1).spot", "Weather copy.spot", "Weather copy 2.spot"] {
            let zip = try await zipped(loose, as: name)

            XCTAssertEqual(try SpotPackage(contentsOf: zip).roots, ["weather.spot"], name)
        }
    }

    private func zipped(_ place: URL, as name: String) async throws -> URL {
        let zip = target.appendingPathComponent(name)
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", place.path, zip.path])
        return zip
    }

    func testAZipOfASpotFolderHoldsThatSpot() async throws {
        let place = target.appendingPathComponent("sent")
        try script("weather.spot/weather.sh", in: place)
        try plain("__MACOSX/._weather.spot", Data("fork".utf8), in: place)

        let zip = try await zipped(place, as: "weather.spot.zip")

        XCTAssertEqual(try SpotPackage(contentsOf: zip).files.map(\.path), ["weather.spot/spot.toml", "weather.spot/weather.sh"])
    }

    func testAZipOfAFolderThatHoldsASpotFolderHoldsThatSpot() async throws {
        let place = target.appendingPathComponent("sent")
        try script("Downloads/weather.spot/weather.sh", in: place)

        let zip = try await zipped(place, as: "Downloads.zip")

        XCTAssertEqual(try SpotPackage(contentsOf: zip).files.map(\.path), ["weather.spot/spot.toml", "weather.spot/weather.sh"])
    }

    func testAZipOfASpotFileHoldsThatSpot() async throws {
        let place = target.appendingPathComponent("sent")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try SpotPackage(naming: [file("weather.spot/weather.sh")]).zip(to: place.appendingPathComponent("Weather.spot"))

        let zip = try await zipped(place, as: "Weather.spot.zip")

        XCTAssertEqual(try SpotPackage(contentsOf: zip).files.map(\.path), ["weather.spot/spot.toml", "weather.spot/weather.sh"])
    }

    func testAZipOfTwoSpotsSaysItOpensOneAtATime() async throws {
        let place = target.appendingPathComponent("sent")
        try script("weather.spot/weather.sh", in: place)
        try script("clock.spot/clock.sh", in: place)

        let zip = try await zipped(place, as: "spots.zip")

        XCTAssertThrowsError(try SpotPackage(contentsOf: zip)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This file holds 2 spots. Openspot opens one spot at a time.")
        }
    }

    func testOnlyAZipThatNamesASpotHoldsOne() async throws {
        let spot = target.appendingPathComponent("spot")
        try script("weather.spot/weather.sh", in: spot)
        let photos = target.appendingPathComponent("photos")
        try plain("beach.png", Data("png".utf8), in: photos)
        try plain("__MACOSX/._weather.spot", Data("fork".utf8), in: photos)

        let spotZip = try await zipped(spot, as: "weather.spot.zip")
        let photosZip = try await zipped(photos, as: "photos.zip")

        XCTAssertTrue(SpotPackage.holdsSpot([spotZip.path]))
        XCTAssertFalse(SpotPackage.holdsSpot([photosZip.path]))
        XCTAssertFalse(SpotPackage.holdsSpot([spotZip.path, spotZip.path]))
    }

    func testOnlyOneSpotGoesIntoAFile() throws {
        let two = try SpotPackage(naming: [file("weather.spot/weather.sh"), file("clock.spot/clock.sh")])

        XCTAssertThrowsError(try two.zip(to: target.appendingPathComponent("Two.spot"))) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "A .spot file holds one spot.")
        }
    }

    func testAZipWithALinkIsRefused() async throws {
        let place = target.appendingPathComponent("linked")
        try script("timer.spot/timer.sh", in: place)
        try FileManager.default.createSymbolicLink(atPath: place.appendingPathComponent("timer.spot/secret").path, withDestinationPath: "/etc/hosts")
        let zip = target.appendingPathComponent("Timer.spot")
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", place.path, zip.path])

        XCTAssertThrowsError(try SpotPackage(contentsOf: zip))
    }

    func testAZipOverTheLimitIsRefusedBeforeItUnpacks() async throws {
        let place = target.appendingPathComponent("place")
        try FileManager.default.createDirectory(at: place.appendingPathComponent("timer.spot"), withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: place.appendingPathComponent("timer.spot/timer.sh"))
        try Data(count: SpotPackage.sizeLimit + 1).write(to: place.appendingPathComponent("timer.spot/big.bin"))
        let zip = target.appendingPathComponent("Timer.spot")
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", place.path, zip.path])

        XCTAssertThrowsError(try SpotPackage(contentsOf: zip)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This spot is over the 64 MB limit.")
        }
    }

    func testASpotFolderOnTheDiskOpensAsItIs() throws {
        try script("timer.spot/timer.sh")

        XCTAssertEqual(try SpotPackage(contentsOf: spots.appendingPathComponent("timer.spot")).files.map(\.path), ["timer.spot/spot.toml", "timer.spot/timer.sh"])
    }

    func testAnEntryThatLeavesTheFolderIsUnsafe() {
        XCTAssertTrue(SpotPackage.isSafe(entry: "timer.spot/timer.sh"))
        XCTAssertFalse(SpotPackage.isSafe(entry: "../timer.sh"))
        XCTAssertFalse(SpotPackage.isSafe(entry: "timer.spot/../../timer.sh"))
        XCTAssertFalse(SpotPackage.isSafe(entry: "/etc/hosts"))
    }

    func testAFileOutsideASpotFolderIsRefused() {
        assertRefused([file("a.sh")], says: "is not in a .spot folder")
        assertRefused([file("home/a.sh")], says: "is not in a .spot folder")
        assertRefused([file("a.spot")], says: "is not in a .spot folder")
    }

    func testNoFilesIsRefused() {
        assertRefused([], says: "holds no files")
    }

    func testAPathThatCouldLeaveTheSpotsFolderIsRefused() {
        for path in ["../a.sh", "/tmp/a.sh", "home.spot/../../a.sh", ".zshrc", "home.spot/.ssh/a", "", "home.spot//a.sh", "a.spot/a\u{0}b", "a.spot/a\nb"] {
            assertRefused([file(path)], says: "cannot use the path")
        }
    }

    func testPathsThatClashAreRefused() {
        assertRefused([file("a.spot/a.sh"), file("A.SPOT/A.SH")], says: "twice")
        assertRefused([file("a.spot/a"), file("a.spot/a/b")], says: "twice")
    }

    func testTextThatHidesItsOrderIsRefused() throws {
        assertRefused([file("a.spot/a.sh", "safe\u{202E}evil")], says: "hidden characters")
    }

    func testAFileOverTheSizeLimitIsRefused() throws {
        assertRefused([SpotPackage.File(path: "a.spot/a.sh", isExecutable: true, contents: Data(count: SpotPackage.sizeLimit + 1))], says: "64 MB")
    }

    func testAddWritesEachFileWithItsMark() throws {
        let spot = try SpotPackage(naming: [file("home.spot/a.sh"), file("home.spot/b", "b", runs: false)])

        try spot.add(to: target)

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: target.appendingPathComponent("home.spot/a.sh").path))
        XCTAssertFalse(FileManager.default.isExecutableFile(atPath: target.appendingPathComponent("home.spot/b").path))
        XCTAssertEqual(try String(contentsOf: target.appendingPathComponent("home.spot/b"), encoding: .utf8), "b")
    }

    func testAddSendsAFileItReplacesToTheBin() throws {
        let old = try script("a.spot/a.sh", "old", in: target)
        let spot = try SpotPackage(naming: [file("a.spot/a.sh", "new")])
        var discarded: [String] = []

        try spot.add(to: target) { url in
            discarded.append(try String(contentsOf: url, encoding: .utf8))
            try FileManager.default.removeItem(at: url)
        }

        XCTAssertEqual(discarded, ["old"])
        XCTAssertEqual(try String(contentsOf: old, encoding: .utf8), "new")
    }

    func testAddLeavesAnEqualFileAlone() throws {
        try script("a.spot/a.sh", "same", in: target)
        let spot = try SpotPackage(naming: [file("a.spot/a.sh", "same")])

        try spot.add(to: target) { _ in XCTFail("An equal file is not replaced.") }
    }

    func testAddDoesNotWriteThroughALinkOrOverAFolder() throws {
        let outside = target.deletingLastPathComponent().appendingPathComponent("outside")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: target.appendingPathComponent("home.spot"), withDestinationURL: outside)
        try FileManager.default.createDirectory(at: target.appendingPathComponent("taken.spot/taken"), withIntermediateDirectories: true)

        let through = try SpotPackage(naming: [file("home.spot/a.sh", "x")])
        XCTAssertThrowsError(try through.add(to: target))
        XCTAssertFalse(FileManager.default.fileExists(atPath: outside.appendingPathComponent("a.sh").path))

        let over = try SpotPackage(naming: [file("taken.spot/taken", "x")])
        XCTAssertThrowsError(try over.add(to: target))
    }

    func testAFileNameComesFromTheNameOfTheSpot() {
        XCTAssertEqual(SpotPackage.fileName(for: "Weather"), "Weather.spot")
        XCTAssertEqual(SpotPackage.fileName(for: "../A/b:c"), "A-b-c.spot")
        XCTAssertEqual(SpotPackage.fileName(for: "..."), "Spot.spot")
    }

    func testOnlyADragOfASpotFileOrFolderAddsASpot() {
        XCTAssertTrue(SpotPackage.isFile(["/a/Weather.spot"]))
        XCTAssertTrue(SpotPackage.isFile(["/a/Weather.SPOT"]))
        XCTAssertFalse(SpotPackage.isFile(["/a/Weather.spot", "/a/b.png"]))
        XCTAssertFalse(SpotPackage.isFile([]))
    }

    func testTextThatIsThePathOfASpotFileNamesIt() throws {
        let file = target.appendingPathComponent("My spot.spot")
        try Data("{}".utf8).write(to: file)
        let path = file.path

        XCTAssertEqual(SpotPackage.file(in: path)?.path, path)
        XCTAssertEqual(SpotPackage.file(in: "  \(path)\n")?.path, path)
        XCTAssertEqual(SpotPackage.file(in: "'\(path)'")?.path, path)
        XCTAssertEqual(SpotPackage.file(in: path.replacingOccurrences(of: " ", with: "\\ "))?.path, path)
        XCTAssertEqual(SpotPackage.file(in: file.absoluteString)?.path, path)
    }

    func testOtherTextNamesNoSpotFile() throws {
        let other = target.appendingPathComponent("notes.txt")
        try Data("x".utf8).write(to: other)

        XCTAssertNil(SpotPackage.file(in: ""))
        XCTAssertNil(SpotPackage.file(in: "weather.spot"))
        XCTAssertNil(SpotPackage.file(in: other.path))
        XCTAssertNil(SpotPackage.file(in: target.appendingPathComponent("gone.spot").path))
    }

    func testTextThatIsThePathOfASpotFolderNamesIt() throws {
        let folder = target.appendingPathComponent("weather.spot")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        XCTAssertEqual(SpotPackage.file(in: folder.path)?.path, folder.path)
    }

    func testTheNoticeWarnsTheSenderAboutSecrets() throws {
        try script("weather.spot/weather.sh")
        try script("home.spot/home.sh")
        try manifest("home.spot", "title = \"A\"\n")
        try plain("home.spot/b", Data("b".utf8))

        XCTAssertEqual(try sharing("weather").notice(name: "Weather"), "Weather copied, with 2 files. Check them for secrets before you send them.")
        XCTAssertEqual(try sharing("home").notice(name: "A"), "A copied, with 3 files. Check them for secrets before you send them.")
    }
}
