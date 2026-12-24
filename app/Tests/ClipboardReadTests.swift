import XCTest
@testable import OpenspotCore

@MainActor
final class ClipboardReadTests: XCTestCase {
    private let clock = FakeClock()
    private let board = FakeClipboard()
    private var folder: URL!
    private var runs: SpotRuns!
    private var api: CommandAPI!

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = SpotRuns(clock: clock.value)
        runs.listen(to: board)
        api = CommandAPI(mac: Mac(clipboard: board), places: .test(["OPENSPOT_CONFIG": folder.path]), runs: runs)
    }

    private func call(_ arguments: [String], verb: String = "read") async throws -> CommandAnswer {
        let request = CommandRequest(arguments: ["clipboard", verb] + arguments, folder: folder.path)
        let work = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request))
        return await work()
    }

    func testWithinPrintsACopyOnlyUntilItIsOlderThanTheSecondsSinceOpenspotFirstSawIt() async throws {
        board.copy("https://a.com/x\n")
        let fresh = try await call(["--within", "120"])
        clock.advance(by: 119)
        let late = try await call(["--within", "120"])
        clock.advance(by: 1)
        let old = try await call(["--within", "120"])
        let plain = try await call([])
        board.copy("two\nlines")
        let next = try await call(["--within", "120"])

        XCTAssertEqual([fresh.output, late.output, old.output, plain.output, next.output], ["https://a.com/x\n", "https://a.com/x\n", "", "https://a.com/x\n", "two\nlines"])
        XCTAssertEqual([fresh.code, old.code], [0, 0])
    }

    func testASecretThatLeavesGivesBackTheEarlierCopyWithItsAge() async throws {
        board.copy("mine")
        _ = try await call(["--within", "120"])
        clock.advance(by: 100)
        _ = try await call(["--text", "tok-123", "--secret"], verb: "copy")
        XCTAssertEqual(board.text(), "tok-123")

        clock.advance(by: Clipboard.secretHold)

        XCTAssertEqual(board.text(), "mine")
        try await wait("the age of the earlier copy") { self.runs.copyWatch.age() == 160 }
    }

    func testASecretStillLeavesAfterAPasteOverIt() async throws {
        for expiresUnderPaste in [false, true] {
            board.copy("mine")
            _ = try await call(["--text", "tok-123", "--secret"], verb: "copy")
            if expiresUnderPaste { clock.advance(by: Clipboard.secretHold - 0.2) }
            _ = try await call(["--text", "x"], verb: "paste")
            try await wait("the hold") { self.clock.isSleeping(for: Clipboard.pasteHold) }
            clock.advance(by: Clipboard.pasteHold)
            if !expiresUnderPaste {
                try await wait("the secret back") { self.board.text() == "tok-123" }
                clock.advance(by: Clipboard.secretHold)
            }
            try await wait("the earlier copy") { self.board.text() == "mine" }
        }
    }

    func testBlocksPrintEachKindOfCopyAsLinesOfItsKind() async throws {
        board.copy("two\nlines")
        let text = try await call(["--blocks"])
        board.copy("https://a.com/x\n")
        let link = try await call(["--blocks"])
        let files = [folder.appendingPathComponent("a.txt"), folder.appendingPathComponent("b.txt")]
        board.copy(files: files)
        let copied = try await call(["--blocks"])

        XCTAssertEqual(text.output, "text=two\\nlines\n")
        XCTAssertEqual(link.output, "url=https://a.com/x\n")
        XCTAssertEqual(copied.output, "file=\(files[0].path)\nfile=\(files[1].path)\n")
    }

    func testBlocksNameTheAppInFrontAtTheCopyAndNoneForACopyWhileThePanelIsOpen() async throws {
        board.front = MacApp(id: "com.apple.Safari", pid: 1, path: "/Applications/Safari.app")
        board.copy("hi")
        let copied = try await call(["--blocks"])
        runs.panelOpened()
        board.copy("again")
        let fromPanel = try await call(["--blocks"])
        runs.panelClosed()
        board.front = MacApp(id: try XCTUnwrap(Bundle.main.bundleIdentifier), pid: 1)
        board.copy("from a row")
        let fromOpenspot = try await call(["--blocks"])

        XCTAssertEqual(copied.output, "text=hi\napp=com.apple.Safari\nicon=/Applications/Safari.app\n")
        XCTAssertEqual(fromPanel.output, "text=again\n")
        XCTAssertEqual(fromOpenspot.output, "text=from a row\n")
    }

    func testBlocksOfACopiedColourCarryItsPeekAfterTheValue() async throws {
        board.copy("#FF3B30")

        let blocks = TextBlock.blocks(in: try await call(["--blocks"]).output)

        XCTAssertEqual(blocks.first?.fields, [.init(key: "text", value: "#FF3B30")])
        XCTAssertEqual(blocks.dropFirst().first?.firstLine, "box=color")
        XCTAssertTrue(blocks.contains { $0.value("action") == "clipboard copy --text 'rgb(255 59 48)'" })
    }

    func testBlocksSaveAPictureToAFile() async throws {
        board.copy(image: Data([1, 2, 3]), kind: "png")

        let answer = try await call(["--blocks"])

        let block = try XCTUnwrap(TextBlock.blocks(in: answer.output).first)
        XCTAssertNil(block.value("picture"))
        let picture = try XCTUnwrap(block.value("file"))
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: picture)), Data([1, 2, 3]))
        XCTAssertTrue(picture.hasSuffix(".png"), picture)
        XCTAssertEqual(block.value("title"), "Copied image")
    }

    func testAPictureIsSavedWhereTheSandboxOfTheSpotThatAsksLetsItRead() async throws {
        let environment = ["HOME": folder.path, "OPENSPOT_CONFIG": folder.path, "TMPDIR": folder.appendingPathComponent("tmp").path]
        let runs = SpotRuns(environment: environment, clock: clock.value)
        let spot = Spot(id: "paint", name: "Paint", url: folder.appendingPathComponent("spots/paint.spot/paint.sh"), dataName: "paint", uses: [.clipboardRead])
        let api = CommandAPI(mac: Mac(clipboard: board), places: .test(environment), runs: runs)
        board.copy(image: Data([1, 2, 3]), kind: "png")

        let request = CommandRequest(arguments: ["clipboard", "read", "--blocks"], folder: folder.path, caller: runs.callers.issue(for: spot))
        let work = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request))
        let answer = await work()
        let file = try XCTUnwrap(TextBlock.blocks(in: answer.output).first?.value("file"), answer.errors)
        let sandbox = try XCTUnwrap(spot.fence(in: [:]))

        XCTAssertTrue(sandbox.allows(reading: URL(fileURLWithPath: file), data: nil, temp: ScriptProcess.tempFolder(base: environment, dataName: try XCTUnwrap(spot.dataName)).path, home: folder.path), file)
    }

    func testTwoReadsOfAnImageAtOneCountSaveTwoFilesAndLeaveTheOtherCopiesOfTheClipboard() async throws {
        let chip = folder.appendingPathComponent("Clipboard/Copied image 7.png")
        try FileManager.default.createDirectory(at: chip.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([9]).write(to: chip)
        board.copy(image: Data([1, 2, 3]), kind: "png")

        let first = try await call(["--blocks"])
        let second = try await call(["--blocks"])

        XCTAssertNotEqual(TextBlock.blocks(in: first.output).first?.value("file"), TextBlock.blocks(in: second.output).first?.value("file"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: chip.path))
    }

    func testASavedPictureIsDroppedAnHourLaterByTheClockOfTheRuns() async throws {
        board.copy(image: Data([1, 2, 3]), kind: "png")
        let saved = try await call(["--blocks"])
        let first = try XCTUnwrap(TextBlock.blocks(in: saved.output).first?.value("file"))
        try FileManager.default.setAttributes([.modificationDate: clock.time], ofItemAtPath: first)

        _ = try await call(["--blocks"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: first))

        clock.advance(by: 3_601)
        _ = try await call(["--blocks"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: first))
    }

    func testBlocksPrintNothingForAPasswordOrAnEmptyText() async throws {
        board.copy(concealed: "hunter2")
        let password = try await call(["--blocks"])
        board.copy("  \n")
        let blank = try await call(["--blocks"])

        XCTAssertEqual([password.output, blank.output], ["", ""])
        XCTAssertEqual([password.code, blank.code], [0, 0])
    }

    func testBlocksPrintNothingForATextOverTheLimitOfAKeptFile() async throws {
        board.copy(String(repeating: "a", count: Int(Timeline.entryLimit) + 1))
        let huge = try await call(["--blocks"])

        XCTAssertEqual(huge.output, "")
    }

    func testBlocksPrintNothingForACopyMarkedTransientOrAutoGenerated() async throws {
        board.copy("generated", marked: ["org.nspasteboard.AutoGeneratedType"])
        let generated = try await call(["--blocks"])
        let plain = try await call([])

        XCTAssertEqual(generated.output, "")
        XCTAssertEqual(plain.output, "generated")
    }

    func testBlocksTakeWithin() async throws {
        board.copy("fresh")
        let fresh = try await call(["--blocks", "--within", "60"])
        clock.advance(by: 61)
        let old = try await call(["--within", "60", "--blocks"])

        XCTAssertEqual([fresh.output, old.output], ["text=fresh\n", ""])
        XCTAssertEqual(CommandLineCall(arguments: ["clipboard", "read", "--blocks"])?.value as? ClipboardCall, .read(within: nil, blocks: true))
    }

    func testWithinTakesAnAgeAboveZeroInSecondsOrWithItsUnit() {
        for words in [["--within"], ["--within", "0"], ["--within", "0m"], ["--within", "soon"], ["--within", "2w"], ["--within", "5", "x"]] {
            XCTAssertNil(CommandLineCall(arguments: ["clipboard", "read"] + words)?.value as? ClipboardCall, words.joined(separator: " "))
        }
        let ages = ["120", "90s", "2m", "1h", "1d"].map { CommandLineCall(arguments: ["clipboard", "read", "--within", $0])?.value as? ClipboardCall }
        XCTAssertEqual(ages, [.read(within: 120), .read(within: 90), .read(within: 120), .read(within: 3_600), .read(within: 86_400)])
    }
}
