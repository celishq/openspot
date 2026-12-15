import XCTest
@testable import OpenspotCore

final class FeedbackSpotTests: BuiltInCase {
    private var effects: (() -> [String])!

    override func setUp() async throws {
        try await super.setUp()
        let real = tools.appendingPathComponent("openspot-real")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", """
        case "$1 $2" in
          'account show') [ -f '\(root.path)/signed' ] && echo signedIn=true || echo signedIn=false; exit 0 ;;
          'account authorize') [ -f '\(root.path)/signed' ] || exit 1; cat > /dev/null; echo 'Nostr signed'; exit 0 ;;
          'app status') echo version=1.4.0; exit 0 ;;
          'spot open') echo "$*" >> '\(root.path)/effects'; exit 0 ;;
        esac
        exec '\(real.path)' "$@"
        """)
        effects = try recordEffects()
        try fake("curl", """
        printf '%s\\n' "$@" > '\(root.path)/curl-args'
        cat > '\(root.path)/curl-body'
        cat '\(root.path)/answer' 2>/dev/null || printf '{"issue":7}'
        printf '\\n%s' "$(cat '\(root.path)/status' 2>/dev/null || echo 201)"
        """)
    }

    private var feedback: Spot {
        get throws {
            try spot("feedback")
        }
    }

    private var sent: [String: Any] {
        get throws {
            let body = try Data(contentsOf: root.appendingPathComponent("curl-body"))
            return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        }
    }

    private var curl: [String] {
        get throws {
            try String(contentsOf: root.appendingPathComponent("curl-args"), encoding: .utf8).split(separator: "\n").map(String.init)
        }
    }

    private func signIn() throws {
        try Data().write(to: root.appendingPathComponent("signed"))
    }

    func testItsPageAsksForTheMessageAContactWhileSignedOutAndWhetherToIncludeDetails() async throws {
        let signedOut = try await feedback.items(timeout: 60)
        try signIn()
        let signedIn = try await feedback.items(timeout: 60)

        XCTAssertEqual(signedOut.fields.map { $0.block.value("field") }, ["message", "contact", "details"])
        XCTAssertEqual(signedIn.fields.map { $0.block.value("field") }, ["message", "details"])
    }

    func testSendPostsTheMessageWithItsContactAndDetailsThenClosesWithAToast() async throws {
        try await feedback.perform("send", input: "input.message=The clock skips\ninput.contact=ana@example.com\ninput.details=true\n", timeout: 60)

        XCTAssertEqual(try sent["message"] as? String, "The clock skips")
        XCTAssertEqual(try sent["contact"] as? String, "ana@example.com")
        XCTAssertTrue(try XCTUnwrap(sent["details"] as? String).contains("Openspot 1.4.0"))
        XCTAssertEqual(try curl.last, "https://api.openspot.sh/feedback")
        XCTAssertFalse(try curl.contains { $0.hasPrefix("Authorization:") })
        XCTAssertEqual(effects(), ["route close", "notify Sent. Thank you for your feedback."])
    }

    func testASignedInSendIsSignedAndHasNoContactAndSendsNoDetailsWhenTheyAreOff() async throws {
        try signIn()

        try await feedback.perform("send", input: "input.message=Hi\ninput.details=false\n", timeout: 60)

        XCTAssertTrue(try curl.contains("Authorization: Nostr signed"))
        XCTAssertNil(try sent["contact"])
        XCTAssertNil(try sent["details"])
    }

    func testARefusalKeepsTheFormWithTheTypedMessageAndSaysWhy() async throws {
        try "429".write(to: root.appendingPathComponent("status"), atomically: true, encoding: .utf8)
        try #"{"error":"You sent more than 5 messages in a minute. Wait a minute, then send it again."}"#.write(to: root.appendingPathComponent("answer"), atomically: true, encoding: .utf8)

        let text = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: feedback, "send", input: "input.message=Still broken\ninput.details=true\n", limit: 60)
        let page = Frame(known: text, kinds: try feedback.kinds)

        XCTAssertEqual(page.fields.first { $0.block.value("field") == "message" }?.block.value("value"), "Still broken")
        XCTAssertTrue(text.contains("value=You sent more than 5 messages in a minute. Wait a minute, then send it again."), text)
        XCTAssertEqual(effects(), [])
    }

    func testSendFeedbackOnACardOpensTheSheetAboutThatSpotAndTheSendNamesIt() async throws {
        try await feedback.perform("about", input: "input.openspot.item=calculator\n", timeout: 60)
        let page = try await feedback.items(timeout: 60)
        try await feedback.perform("send", input: "input.message=Wrong sum\ninput.details=false\n", timeout: 60)

        XCTAssertEqual(effects(), ["spot open openspot/feedback", "route close", "notify Sent. Thank you for your feedback."])
        XCTAssertEqual(page.root?.value(RootKey.title), "Feedback about calculator")
        XCTAssertEqual(try sent["details"] as? String, "Spot: calculator")
    }

    func testTheTypedMessageWaitsAsADraftUntilItIsSent() async throws {
        _ = try await feedback.answer("message", input: "input.message=Half a thought\ninput.details=true\n", timeout: 60)
        let reopened = try await feedback.items(timeout: 60)
        try await feedback.perform("send", input: "input.message=Half a thought\ninput.details=true\n", timeout: 60)
        let afterSend = try await feedback.items(timeout: 60)

        XCTAssertEqual(reopened.fields.first { $0.block.value("field") == "message" }?.block.value("value"), "Half a thought")
        XCTAssertEqual(afterSend.fields.first { $0.block.value("field") == "message" }?.block.value("value") ?? "", "")
    }
}
