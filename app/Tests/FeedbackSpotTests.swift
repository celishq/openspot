import XCTest
@testable import OpenspotCore

final class FeedbackSpotTests: BuiltInCase {
    private let address = "https://api.openspot.sh/feedback"

    override func setUp() async throws {
        try await super.setUp()
        let real = tools.appendingPathComponent("openspot-real")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", """
        case "$1 $2" in
          'account show') [ -f '\(root.path)/signed' ] && echo signedIn=true || echo signedIn=false; exit 0 ;;
          'app status') printf 'version=1.4.0\\nmacos=26.2\\nmodel=Mac16,1\\n'; exit 0 ;;
          'spot open' | 'route close') echo "$*" >> '\(root.path)/effects'; exit 0 ;;
        esac
        case "$1" in notify) echo "$*" >> '\(root.path)/effects'; exit 0 ;; esac
        exec '\(real.path)' "$@"
        """)
        runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        answer(status: 201, body: #"{"issue":7}"#)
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

    private var sent: [String: Any] {
        get throws {
            let request = try XCTUnwrap(request)
            var body = request.httpBody ?? Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { body.append(buffer, count: count) }
                stream.close()
            }
            return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        }
    }

    private func signIn() throws {
        try Data().write(to: root.appendingPathComponent("signed"))
        try places.account.keep(try DemoAccount.alice.key())
        runs.api = api
    }

    private func value(of field: String, in page: Frame) -> String? {
        page.fields.first { $0.block.value("field") == field }?.block.value("value")
    }

    func testItsPageAsksForTheMessageAContactWhileSignedOutAndWhetherToIncludeDetails() async throws {
        let signedOut = try await run("show")
        try signIn()
        let signedIn = try await run("show")

        XCTAssertEqual(signedOut.fields.map { $0.block.value("field") }, ["message", "contact", "details"])
        XCTAssertEqual(signedIn.fields.map { $0.block.value("field") }, ["message", "details"])
    }

    func testAnUnsignedSendPostsTheMessageWithItsContactAndDetailsThenClosesWithAToast() async throws {
        _ = try await text("send", "input.message=The clock skips\ninput.contact= ana@example.com \ninput.details=true\n")

        XCTAssertEqual(try sent["message"] as? String, "The clock skips")
        XCTAssertEqual(try sent["contact"] as? String, "ana@example.com")
        XCTAssertEqual(try sent["details"] as? String, "Openspot 1.4.0\nmacOS 26.2\nMac16,1")
        XCTAssertNil(request?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(effects, ["route close", "notify Sent. Thank you for your feedback."])
    }

    func testASignedSendIsSignedAndHasNoContactAndNoDetailsWhenTheyAreOff() async throws {
        try signIn()

        _ = try await text("send", "input.message=Hi\ninput.contact=someone@else.com\ninput.details=false\n")

        XCTAssertTrue(request?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
        XCTAssertNil(try sent["contact"])
        XCTAssertNil(try sent["details"])
    }

    func testARefusalKeepsTheTypedMessageAndShowsTheReasonOfTheServer() async throws {
        answer(status: 429, body: #"{"error":"You sent more than 5 messages in a minute. Wait a minute, then send it again."}"#)

        let output = try await text("send", "input.message=Still broken\ninput.details=true\n")

        XCTAssertEqual(value(of: "message", in: Frame(known: output, kinds: try feedback.kinds)), "Still broken")
        XCTAssertTrue(output.contains("value=You sent more than 5 messages in a minute. Wait a minute, then send it again."), output)
        XCTAssertEqual(effects, [])
    }

    func testSendFeedbackOnACardOpensTheSheetAboutThatSpotAndTheSendNamesIt() async throws {
        _ = try await text("about", "input.openspot.item=calculator\n")
        let page = try await run("show")
        _ = try await text("send", "input.message=Wrong sum\ninput.details=false\n")

        XCTAssertEqual(effects, ["spot open openspot/feedback", "route close", "notify Sent. Thank you for your feedback."])
        XCTAssertEqual(page.root?.value(RootKey.title), "Feedback about calculator")
        XCTAssertEqual(try sent["details"] as? String, "Spot: calculator")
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
