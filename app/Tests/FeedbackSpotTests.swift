import XCTest
@testable import OpenspotCore

final class FeedbackSpotTests: BuiltInCase {
    private let address = "https://api.openspot.sh/spots/feedback"

    override func setUp() async throws {
        try await super.setUp()
        let real = tools.appendingPathComponent("openspot-real")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", """
        case "$1 $2" in
          'app status') printf 'version=1.4.0\\nmacos=26.2\\nmodel=Mac16,1\\n'; exit 0 ;;
          'spot stats') printf 'item=caffeinate\\ntitle=Caffeinate\\nlast=2026-12-15T01:33:05Z\\n\\nitem=openspot/feedback\\ntitle=Send Feedback\\nlast=2026-12-15T01:50:00Z\\n\\nitem=links\\ntitle=Links\\nlast=2026-12-15T01:43:52Z\\n\\nitem=clipboard\\ntitle=Clipboard\\n\\nuse=1\\nspot=links\\n'; exit 0 ;;
          'spot open' | 'route close') echo "$*" >> '\(root.path)/effects'; exit 0 ;;
        esac
        case "$1" in notify) echo "$*" >> '\(root.path)/effects'; exit 0 ;; esac
        exec '\(real.path)' "$@"
        """)
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
        runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        answer(status: 200, body: "out=\nissue=https://github.com/celis-ai/openspot/issues/7\n")
    }

    private var feedback: Spot {
        get throws {
            try spot("feedback")
        }
    }

    private var effects: [String] {
        ((try? String(contentsOf: root.appendingPathComponent("effects"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func answer(status: Int, body: String) {
        FakeWeb.answers.withLock { $0[address] = .init(status: status, body: Data(body.utf8), headers: ["Content-Type": "application/json"]) }
    }

    private func text(_ handler: String, _ input: String = "") async throws -> String {
        try await runs.answer(of: feedback, handler, input: input.isEmpty ? nil : input, limit: 60)
    }

    private func run(_ handler: String, _ input: String = "") async throws -> Frame {
        Frame(known: try await text(handler, input), kinds: try feedback.kinds)
    }

    private var request: URLRequest? {
        FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == address } }
    }

    private var body: String {
        get throws {
            let request = try XCTUnwrap(request)
            var body = request.httpBody ?? Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { body.append(buffer, count: count) }
                stream.close()
            }
            return String(decoding: body, as: UTF8.self)
        }
    }

    private var sent: [String: String] {
        get throws {
            try body.split(separator: "\n").reduce(into: [:]) { lines, line in
                let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                lines[String(parts[0])] = parts.count > 1 ? String(parts[1]) : ""
            }
        }
    }

    private func value(of field: String, in page: Frame) -> String? {
        page.fields.first { $0.block.value("field") == field }?.block.value("value")
    }

    func testItSendsOnlyToOpenspot() throws {
        XCTAssertEqual(SpotReach(spot: try feedback).sends, .sites(["api.openspot.sh"]))
    }

    func testItIsFoundInSearchAndOffersNoRowToTheMenuOfACard() throws {
        XCTAssertTrue(try feedback.isFound)
        XCTAssertEqual(try feedback.offeredActions, [])
    }

    func testItsPageAsksWhatItIsAboutTheMessageAContactAndWhetherToIncludeDetails() async throws {
        let page = try await run("show")

        XCTAssertEqual(page.fields.map { $0.block.value("field") }, ["about", "message", "contact", "details"])
        XCTAssertEqual(page.fields.first { $0.block.value("field") == "contact" }?.block.value("placeholder"), "Your email or handle, if you'd like a reply")
    }

    func testItsOnlyButtonIsSend() async throws {
        let output = try await text("show")

        XCTAssertEqual(output.components(separatedBy: "\n").filter { $0.hasPrefix("button=") }, ["button=send"])
    }

    func testAboutOffersOpenspotThenYourSpotsUsedLastNewestFirst() async throws {
        let output = try await text("show")
        let options = output.components(separatedBy: "\n\n").filter { $0.contains("\nparent=about") }
        let titles = options.compactMap { $0.components(separatedBy: "\n").first { $0.hasPrefix("title=") }?.dropFirst(6) }

        XCTAssertEqual(titles, ["Openspot", "Links", "Caffeinate"])
    }

    func testASendIsTheWordSendToTheFeedbackSpotOfTheServerUnsignedThenClosesWithAToast() async throws {
        _ = try await text("send", "input.message=The clock skips\ninput.contact= ana@example.com \ninput.details=true\n")

        XCTAssertEqual(request?.httpMethod, "POST")
        XCTAssertEqual(try body, "arg=send\ninput.message=The clock skips\ninput.details=Openspot 1.4.0\\nmacOS 26.2\\nMac16,1\ninput.contact=ana@example.com\n")
        XCTAssertNil(request?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(effects, ["route close", "notify Sent. Thank you for your feedback."])
    }

    func testASendEscapesEachBackslashAndNewlineAndLeavesOutWhatIsEmpty() async throws {
        _ = try await text("send", "input.message=Line one\\nC:\\\\temp\ninput.contact=\ninput.details=false\n")

        XCTAssertEqual(try sent["input.message"], "Line one\\nC:\\\\temp")
        XCTAssertNil(try sent["input.contact"])
        XCTAssertNil(try sent["input.details"])
    }

    func testARefusalKeepsTheTypedMessageAndShowsTheReasonOfTheServer() async throws {
        answer(status: 429, body: #"{ "error": "You sent more than 5 messages in a minute. Wait a minute, then send it again." }"#)

        let output = try await text("send", "input.message=Still broken\ninput.details=true\n")

        XCTAssertEqual(value(of: "message", in: Frame(known: output, kinds: try feedback.kinds)), "Still broken")
        XCTAssertTrue(output.contains("value=You sent more than 5 messages in a minute. Wait a minute, then send it again."), output)
        XCTAssertEqual(effects, [])
    }

    func testTheSpotChosenInAboutStaysChosenAndTheSendNamesIt() async throws {
        _ = try await text("about", "input.about=links\ninput.message=Wrong link\n")
        let page = try await run("show")
        _ = try await text("send", "input.about=links\ninput.message=Wrong link\ninput.details=false\n")

        XCTAssertEqual(value(of: "about", in: page), "links")
        XCTAssertEqual(try sent["input.details"], "Spot: links")
    }

    func testASendAboutOpenspotNamesNoSpot() async throws {
        _ = try await text("send", "input.about=openspot\ninput.message=Hi\ninput.details=false\n")

        XCTAssertNil(try sent["input.details"])
    }

    func testTheTypedMessageWaitsAsADraftUntilItIsSent() async throws {
        _ = try await text("message", "input.message=Half a thought\ninput.details=true\n")
        let reopened = try await run("show")
        _ = try await text("send", "input.message=Half a thought\ninput.details=true\n")
        let afterSend = try await run("show")

        XCTAssertEqual(value(of: "message", in: reopened), "Half a thought")
        XCTAssertEqual(value(of: "message", in: afterSend) ?? "", "")
    }
}
