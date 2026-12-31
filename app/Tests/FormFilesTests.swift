import XCTest
@testable import OpenspotCore

@MainActor
final class FormFilesTests: PanelCase {
    private let server = "https://\(UUID().uuidString.lowercased()).example.com"
    private var spotURL: String { "\(server)/spots/receipts" }

    private func serve(_ url: String, _ status: Int = 200, _ body: String = "") {
        FakeWeb.answers.withLock { $0[url] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func asked(_ url: String) -> [URLRequest] {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == url } }
    }

    private func body(of request: URLRequest) throws -> String {
        let stream = try XCTUnwrap(request.httpBodyStream)
        stream.open()
        defer { stream.close() }
        var bytes = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&chunk, maxLength: chunk.count), count > 0 { bytes.append(contentsOf: chunk.prefix(count)) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func file(_ name: String, _ text: String = "five5") throws -> String {
        let file = folder.appendingPathComponent(name)
        try Data(text.utf8).write(to: file)
        return file.path
    }

    private func serveLink(to storage: String = "https://storage.example.com/one") {
        serve("\(spotURL)/files", 200, #"{"url":"\#(storage)","headers":{"content-type":"text/plain"},"file":"upload:1/a.txt"}"#)
    }

    private func openForm(_ type: String = "file", value: String = "", after: String = "") async throws {
        let spot = spots.appendingPathComponent("receipts.spot")
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)
        try "main = '\(spotURL)'\ntitle = 'Receipts'\n[uses]\nnetwork = 'Runs on a server.'\n[on]\n'openspot.sheet.open' = true\n[actions.attach]\ninputs.receipt = { type = '\(type)', required = true }\n".write(to: spot.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        serve(spotURL, 200, "form=attach\ntitle=Attach\n\nfield=receipt\ntype=\(type)\ntitle=Receipt\nrequired=true\n\(value)\(after)")
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration)
        await openPanel()
        model.press("receipts")
        try await wait("the form") { self.model.form?.draft.form.title == "Attach" }
    }

    private var files: [FormFile] {
        model.form?.draft.files.of("receipt") ?? []
    }

    func testAChosenFileGoesToItsLinkAndTheActionGetsItsText() async throws {
        serveLink()
        serve("https://storage.example.com/one")
        try await openForm()
        host.chosenPaths = [try file("a.txt")]
        let height = try XCTUnwrap(model.formRect?.height)

        model.chooseFormFiles(for: "receipt")
        try await wait("the sent file") { self.files.map(\.state) == [.sent("upload:1/a.txt")] }

        XCTAssertEqual(host.picks, [FilePick(takes: ["*"])])
        XCTAssertGreaterThan(try XCTUnwrap(model.formRect?.height), height)
        XCTAssertEqual(try body(of: try XCTUnwrap(asked("\(spotURL)/files").last)), "arg=attach\ninput=receipt\nname=a.txt\nsize=5\ntype=text/plain\n")
        let put = try XCTUnwrap(asked("https://storage.example.com/one").last)
        XCTAssertEqual([put.httpMethod, put.value(forHTTPHeaderField: "content-type"), put.value(forHTTPHeaderField: "Authorization")], ["PUT", "text/plain", nil])

        let before = asked(spotURL).count
        model.submitForm()
        try await wait("the action") { self.asked(self.spotURL).count > before }
        let act = try body(of: try XCTUnwrap(asked(spotURL).last))
        XCTAssertTrue(act.hasPrefix("arg=attach\n") && act.contains("input.receipt=upload:1/a.txt\n"), act)
    }

    func testASaveWaitsForItsFilesAndAFailedOneSaysWhyAndGoesAgain() async throws {
        serve("\(spotURL)/files", 403, #"{"error":"You can't run receipts.attach on this server."}"#)
        try await openForm()
        model.addFormFiles([try file("a.txt")], to: "receipt")
        try await wait("the failure") { self.files.first?.failure == "You can't run receipts.attach on this server." }
        XCTAssertEqual(host.notes, [])
        XCTAssertGreaterThan(SpotTokens.formFileHeight(files[0]), SpotTokens.listRow)
        model.submitForm()
        XCTAssertEqual(host.notes, ["a.txt wasn't sent. Try again, or remove it."])
        XCTAssertNil(model.formPane.saving)

        FakeWeb.answers.withLock { $0["\(self.spotURL)/files"] = nil }
        model.resendFormFile(try XCTUnwrap(files.first?.id))
        try await wait("the second try") { self.files.first?.state == .coming }
        model.submitForm()
        XCTAssertEqual(model.formPane.saving, "Sending files…")

        model.removeFormFile(try XCTUnwrap(files.first?.id))
        XCTAssertNil(model.formPane.saving)
        XCTAssertNotNil(model.form)
    }

    func testAnEmptyFieldIsToldAtOnceWhileAFileIsOnItsWay() async throws {
        try await openForm(after: "\nfield=order\ntitle=Order\nrequired=true\n")
        model.addFormFiles([try file("a.txt")], to: "receipt")
        try await wait("the send") { self.files.first?.state == .coming }

        model.submitForm()

        XCTAssertNil(model.formPane.saving)
        XCTAssertEqual(host.notes, ["Enter a value for Order."])
    }

    func testAFileAddedWhileASaveWaitsGoesWithIt() async throws {
        try await openForm("[file]")
        model.addFormFiles([try file("a.txt")], to: "receipt")
        try await wait("the send") { self.files.first?.state == .coming }
        model.submitForm()
        XCTAssertEqual(model.formPane.saving, "Sending files…")

        model.addFormFiles([try file("b.txt")], to: "receipt")

        try await wait("the second file") { self.files.map(\.name) == ["a.txt", "b.txt"] }
        XCTAssertEqual(model.formPane.saving, "Sending files…")
    }

    func testAFileThatFailsWithThePanelHiddenIsTold() async throws {
        serve("\(spotURL)/files", 403, #"{"error":"You can't run receipts.attach on this server."}"#)
        try await openForm()
        model.isShown = false
        model.addFormFiles([try file("a.txt")], to: "receipt")
        try await wait("the failure") { self.files.first?.failure != nil }
        XCTAssertEqual(host.notes, ["a.txt wasn't sent. You can't run receipts.attach on this server."])
    }

    func testAFormOfAnActionOffersOnlyTheFilesThatItTakes() throws {
        let manifest = Manifest(text: "main = 'a.sh'\n[actions.take]\ntakes = ['image']\ninputs.photos = { type = '[file]', required = true }", folder: "/spots/take")
        let field = try XCTUnwrap(manifest.actions.first?.itemForm().fields.first)
        XCTAssertEqual(field.pick, FilePick(takes: ["image"], isMany: true))
        XCTAssertEqual([FilePick(takes: ["image", "folder"]), FilePick(takes: [])].map(\.withoutFolders.takesFolders), [false, false])
    }

    func testAStorageThatRefusesAFileAndAnAddressThatIsNotHttpsFail() async throws {
        serveLink(to: "https://storage.example.com/refused")
        serve("https://storage.example.com/refused", 403)
        try await openForm()
        model.addFormFiles([try file("a.txt")], to: "receipt")
        try await wait("the refusal") { self.files.first?.failure == "The storage at storage.example.com refused it with 403." }

        serveLink(to: "http://storage.example.com/plain")
        model.addFormFiles([try file("b.txt")], to: "receipt")
        try await wait("the plain address") { self.files.map(\.name) == ["b.txt"] && self.files.first?.failure?.contains("not https") == true }
        XCTAssertTrue(asked("http://storage.example.com/plain").isEmpty)
    }

    func testAFileThatTheServerNamesIsNeverRead() async throws {
        serveLink()
        let secret = try file("secret.txt")
        try await openForm(value: "value=\(secret)\n")

        XCTAssertTrue(files.isEmpty)
        XCTAssertTrue(asked("\(spotURL)/files").isEmpty)
    }

    func testAListTakesDroppedAndPastedFilesAndDeleteRemovesTheLast() async throws {
        serveLink()
        serve("https://storage.example.com/one")
        try await openForm("[file]")
        XCTAssertTrue(model.dropFormFiles([try file("a.txt"), folder.path]))
        try await wait("both") { self.files.map(\.state) == [.sent("upload:1/a.txt"), .failed("A folder can't be sent. Compress it first.")] }

        model.focusFormField("receipt")
        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace")))
        XCTAssertEqual(files.map(\.name), ["a.txt"])
        XCTAssertEqual(model.form?.draft.values["receipt"], "upload:1/a.txt")

        host.pastedPaths = [try file("c.txt")]
        XCTAssertTrue(model.pasteFormFiles())
        try await wait("the pasted file") { self.files.map(\.state) == [.sent("upload:1/a.txt"), .sent("upload:1/a.txt")] }
        let before = asked(spotURL).count
        model.submitForm()
        try await wait("the action") { self.asked(self.spotURL).count > before }
        let act = try body(of: try XCTUnwrap(asked(spotURL).last))
        XCTAssertTrue(act.contains("input.receipt=upload:1/a.txt\ninput.receipt=upload:1/a.txt\n"), act)
    }

    func testAFormOfASpotOnTheMacTakesThePathAndSendsNothing() async throws {
        try script("asks", toml: "title = 'Asks'\n[on]\n'openspot.sheet.open' = true\n[actions.take]\ninputs.file = 'file'", "printf 'form=take\\ntitle=Take\\n\\nfield=file\\ntype=file\\ntitle=File\\n'")
        await openPanel()
        model.press("asks")
        try await wait("the form") { self.model.form?.draft.form.title == "Take" }
        let path = try file("a.txt")
        host.chosenPaths = [path]

        model.chooseFormFiles(for: "file")

        try await wait("the path") { self.model.form?.draft.values["file"] == path }
        XCTAssertEqual(host.picks, [FilePick(takes: [])])
    }
}
