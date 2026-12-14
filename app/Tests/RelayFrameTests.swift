import XCTest
@testable import OpenspotCore

final class RelayFrameTests: XCTestCase {
    private func event(_ kind: Int) throws -> NostrEvent {
        try NostrEvent.sign(kind: kind, tags: [], content: "", by: DemoAccount.alice.key(), at: Date(timeIntervalSince1970: 100))
    }

    func testAFrameOfTheRelayReadsAsAnEventAnEndAnAnswerOrAChallenge() throws {
        let release = try event(1063)

        XCTAssertEqual(RelayFrame(text: #"["EVENT","s1",\#(release.line)]"#), .event("s1", release))
        XCTAssertEqual(RelayFrame(text: #"["EOSE","s1"]"#), .end("s1"))
        XCTAssertEqual(RelayFrame(text: #"["OK","abc",false,"restricted: no"]"#), .answer("abc", isAccepted: false, message: "restricted: no"))
        XCTAssertEqual(RelayFrame(text: #"["CLOSED","s1","error: gone"]"#), .closed("s1", message: "error: gone"))
        XCTAssertEqual(RelayFrame(text: #"["AUTH","challenge"]"#), .challenge("challenge"))
        XCTAssertNil(RelayFrame(text: "not json"))
    }

    func testAFrameToTheRelayPostsAnEventSignsInOrAsksForEvents() throws {
        let release = try event(1063)

        XCTAssertEqual(RelayFrame.post(release), #"["EVENT",\#(release.line)]"#)
        XCTAssertEqual(RelayFrame.signIn(release), #"["AUTH",\#(release.line)]"#)
        XCTAssertEqual(RelayFrame.ask("s1", RelayFilter(ids: ["a"], kinds: [1063], tags: ["e": ["b"]])), ##"["REQ","s1",{"ids":["a"],"kinds":[1063],"#e":["b"]}]"##)
    }

    func testASignInAnswersTheChallengeOfTheRelay() throws {
        let relay = try XCTUnwrap(URL(string: "ws://localhost:8787"))

        let event = try RelaySignIn(key: DemoAccount.alice.key()).event(answering: "c1", of: relay)

        XCTAssertEqual(event.kind, 22242)
        XCTAssertEqual(event.tags, [["relay", "ws://localhost:8787"], ["challenge", "c1"]])
        XCTAssertTrue(event.isAuthentic)
    }
}
