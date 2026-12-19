import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentPipeTests: AttachmentCase {
    private let tab = ActionKey(name: "tab")
    private let board = FakeClipboard()

    override func setUp() async throws {
        try await super.setUp()
        listen(CommandAPI(mac: Mac(clipboard: board), places: model.files, app: ModelApp(model: model), runs: model.runs))
    }

    private var picture: Data {
        Data([0x89, 0x50, 0x4E, 0x47]) + Data((0..<4096).map { UInt8($0 % 256) })
    }

    private func squeeze(takes: String = "takes = ['image']\n", output: Bool = false, run: String? = nil) throws {
        let out = output ? "outputs.picture = 'pipe'\n" : ""
        let body = run ?? "\(cli) pipe in > '\(path("piped"))'"
        try script("squeeze", toml: "title = 'Squeeze'\n[actions.squeeze]\ntitle = 'Squeeze'\noffers = ['attachments']\n\(takes)inputs.picture = { type = 'pipe', required = true }\n\(out)", """
        case "$1" in
          squeeze) grep '^input\\.' >> '\(path("squeeze-inputs"))'; \(body) 2>> '\(path("squeeze-errors"))'; echo $? >> '\(path("squeeze-done"))' ;;
        esac
        """)
    }

    private func openCopy() async throws {
        try script("copy", toml: "title = 'copy'\nuses = { attachment = '', clipboard-read = '' }\n\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) \(cli) attachment add clipboard ;;
        esac
        """)
        await open()
        try await wait("the value of the copy") { self.chips.first?.value != nil }
    }

    private func give() async throws {
        try await wait("the value") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(model.menu?.shown.first?.title, "Squeeze")
        pressReturn()
        try await wait("the end of the action") { self.log("squeeze-done").count == 1 }
    }

    private var piped: Data? {
        FileManager.default.contents(atPath: path("piped"))
    }

    func testACopiedPictureReachesPipeInByteForByteAndNoFileIsWritten() async throws {
        board.copy(image: picture, kind: "png")
        try squeeze()
        try await openCopy()
        let file = try XCTUnwrap(chips.first?.value?.texts.first)

        try await give()

        XCTAssertEqual(log("squeeze-done"), ["0"], log("squeeze-errors").joined(separator: "\n"))
        XCTAssertEqual(piped, picture)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file))
        XCTAssertEqual(log("squeeze-inputs"), ["input.openspot.title=Copied image"])
    }

    func testAnActionThatKeepsThePanelGivesItsStreamOnceToTheCallOfItsSheetsForm() async throws {
        board.copy(image: picture, kind: "png")
        try script("squeeze", toml: "title = 'Squeeze'\n[actions.squeeze]\ntitle = 'Squeeze'\nclose = false\noffers = ['attachments']\ntakes = ['image']\ninputs.picture = { type = 'pipe', required = true }\ninputs.level = 'text'\n", """
        case "$1" in
          show) grep '^input\\.' >> '\(path("show-inputs"))'; \(cli) pipe in > /dev/null 2>&1; echo $? >> '\(path("show-pipe"))'; printf 'form=squeeze\\ntitle=Squeeze\\n\\nfield=level\\ntitle=Level\\n' ;;
          squeeze) grep '^input\\.' >> '\(path("squeeze-inputs"))'; \(cli) pipe in > '\(path("piped"))' 2>> '\(path("squeeze-errors"))'; echo $? >> '\(path("squeeze-done"))' ;;
        esac
        """)
        try await openCopy()
        XCTAssertTrue(model.handleKey(tab))
        pressReturn()
        try await wait("the form of the sheet") { self.model.form?.draft.form.title == "Squeeze" }

        model.setFormValue("9", for: "level")
        model.submitForm()
        try await wait("the call of the form") { self.log("squeeze-done").count == 1 }

        XCTAssertTrue(log("show-inputs").contains("input.openspot.title=Copied image"), "\(log("show-inputs"))")
        XCTAssertEqual(log("show-pipe"), ["2"])
        XCTAssertEqual(log("squeeze-done"), ["0"], log("squeeze-errors").joined(separator: "\n"))
        XCTAssertEqual(piped, picture)
        XCTAssertEqual(Set(log("squeeze-inputs")), ["input.level=9", "input.openspot.title=Copied image"])
    }

    func testAFileAttachmentReachesPipeInAsItsBytes() async throws {
        let shot = path("shot.png")
        try picture.write(to: URL(fileURLWithPath: shot))
        try squeeze()
        try source("finder", adds: "file='\(shot)'")
        await open()

        try await give()

        XCTAssertEqual(log("squeeze-done"), ["0"], log("squeeze-errors").joined(separator: "\n"))
        XCTAssertEqual(piped, picture)
    }

    func testATextReachesPipeInAsItsUTF8() async throws {
        try squeeze(takes: "")
        try source("words", adds: "text='naïve words'")
        await open()

        try await give()

        XCTAssertEqual(piped, Data("naïve words".utf8))
    }

    func testAPipeActionThatTakesImagesDoesNotShowForText() async throws {
        try squeeze()
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "squeeze" })

        XCTAssertTrue(spot.offers(Thing(files: FileKinds(["/a/shot.png"], kinds: ["/a/shot.png": .file]))))
        XCTAssertFalse(spot.offers(Thing(text: "words")))
        XCTAssertFalse(spot.offers(Thing(files: FileKinds(["/a/notes.pdf"], kinds: ["/a/notes.pdf": .file]))))
        XCTAssertFalse(spot.offers(Thing(files: FileKinds(["/a/a.png", "/a/b.png"], kinds: ["/a/a.png": .file, "/a/b.png": .file]))))
        XCTAssertFalse(spot.offers(Thing(files: FileKinds(["/a/c.png"], kinds: ["/a/c.png": .folder]))))
    }

    func testADropOnTheCardPipesTheFilesBytes() async throws {
        let shot = path("shot.png")
        try picture.write(to: URL(fileURLWithPath: shot))
        try squeeze()
        await open()
        try await wait("the card") { self.model.runsByID["squeeze"] != nil }

        XCTAssertTrue(try XCTUnwrap(model.runsByID["squeeze"]).drop(Thing(files: FileKinds([shot], kinds: [shot: .file]))))

        try await wait("the end of the action") { self.log("squeeze-done").count == 1 }
        XCTAssertEqual(piped, picture)
    }

    func testAPipeOutputOfAnAttachmentActionIsCopied() async throws {
        board.copy(image: picture, kind: "png")
        try squeeze(output: true, run: "\(cli) pipe in | \(cli) pipe out")
        try await openCopy()
        let copies = board.count()

        try await give()

        XCTAssertEqual(log("squeeze-done"), ["0"], log("squeeze-errors").joined(separator: "\n"))
        try await wait("the copy") { self.board.count() == copies + 1 }
        XCTAssertEqual(board.image(), picture)
    }

    func testATextPipeOutputIsCopiedAsText() async throws {
        try squeeze(takes: "", output: true, run: "\(cli) pipe in | tr a-z A-Z | \(cli) pipe out")
        try source("words", adds: "text='loud words'")
        await open()

        try await give()

        try await wait("the copy") { self.board.text() == "LOUD WORDS" }
    }
}
