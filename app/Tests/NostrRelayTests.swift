import XCTest
@testable import OpenspotCore

final class NostrRelayTests: XCTestCase {
    private var relay: LocalRelay?

    override func tearDown() {
        relay?.stop()
    }

    private func url(greeting: [String] = [], answers: @escaping @Sendable (String) -> [String]) async throws -> URL {
        let made = try LocalRelay(greeting: greeting, answers: answers)
        relay = made
        try await wait("the port of the relay") { made.url != nil }
        return try XCTUnwrap(made.url)
    }

    private func key() throws -> AccountKey {
        try AccountKey(words: DemoAccount.alice.phrase.split(separator: " ").map(String.init), index: 0)
    }

    private static func parts(_ text: String) -> [Any] {
        (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [Any] ?? []
    }

    private func reason(_ work: () async throws -> Void) async -> String {
        do {
            try await work()
            return ""
        } catch {
            return error.localizedDescription
        }
    }

    func testARequestReadsTheEventsUpToTheEndAndLeavesNoConnection() async throws {
        let event = try NostrEvent.sign(kind: 7, tags: [], content: "héllo", by: key())
        let url = try await url { text in
            let id = Self.parts(text)[1]
            return ["[\"EVENT\",\"\(id)\",\(event.line)]", "[\"NOTICE\",\"hi\"]", "[\"EOSE\",\"\(id)\"]"]
        }

        for _ in 0 ..< 3 {
            let events = try await NostrRelay(url: url).events(RelayFilter(kinds: [7]), signedIn: nil)
            XCTAssertEqual(events.map(\.content), ["héllo"])
        }

        try await wait("the end of each connection") { self.relay?.open == 0 }
        XCTAssertEqual(relay?.heard.count, 3)
    }

    func testARequestSignsInBeforeItAsks() async throws {
        let url = try await url(greeting: ["[\"AUTH\",\"riddle\"]"]) { text in
            let parts = Self.parts(text)
            if parts[0] as? String == "AUTH" { return ["[\"OK\",\"\((parts[1] as? [String: Any])?["id"] ?? "")\",true,\"\"]"] }
            return ["[\"EOSE\",\"\(parts[1])\"]"]
        }

        _ = try await NostrRelay(url: url).events(RelayFilter(kinds: [7]), signedIn: RelaySignIn(key: key()))

        XCTAssertEqual(relay?.heard.compactMap { Self.parts($0).first as? String }, ["AUTH", "REQ"])
        XCTAssertTrue(relay?.heard.first?.contains("riddle") == true)
    }

    func testAnEventMadeFromWhatTheRelayHoldsIsReadSignedInAndPublishedOnOneConnection() async throws {
        let held = try NostrEvent.sign(kind: 7, tags: [], content: "held", by: key())
        let key = try key()
        let url = try await url(greeting: ["[\"AUTH\",\"riddle\"]"]) { text in
            let parts = Self.parts(text)
            guard parts[0] as? String == "REQ" else { return ["[\"OK\",\"\((parts[1] as? [String: Any])?["id"] ?? "")\",true,\"\"]"] }
            return ["[\"EVENT\",\"\(parts[1])\",\(held.line)]", "[\"EOSE\",\"\(parts[1])\"]"]
        }

        try await NostrRelay(url: url).publish(signedIn: RelaySignIn(key: key), after: RelayFilter(kinds: [7])) { events in
            try NostrEvent.sign(kind: 7, tags: [], content: "after \(events.map(\.content))", by: key)
        }

        XCTAssertEqual(relay?.heard.compactMap { Self.parts($0).first as? String }, ["AUTH", "REQ", "EVENT"])
        XCTAssertTrue(relay?.heard.last?.contains("held") == true)
        XCTAssertEqual(relay?.opened, 1)
    }

    func testAPublishedEventThatTheRelayRefusesFailsWithItsWords() async throws {
        let event = try NostrEvent.sign(kind: 7, tags: [], content: "", by: key())
        let url = try await url { _ in ["[\"OK\",\"\(event.id)\",false,\"invalid: no\"]"] }

        let reason = await reason { try await NostrRelay(url: url).publish(event) }

        XCTAssertEqual(reason, "127.0.0.1 refused it: invalid: no.")
    }

    func testARelayThatSaysNothingEndsTheRequestAtItsLimitAndLeavesNoConnection() async throws {
        let url = try await url { _ in [] }

        let reason = await reason { _ = try await NostrRelay(url: url, wait: 1).events(RelayFilter(kinds: [7]), signedIn: nil) }

        XCTAssertEqual(reason, "127.0.0.1 did not answer in 1 seconds.")
        try await wait("the end of the connection") { self.relay?.open == 0 }
    }

    func testAStoppedRequestLeavesNoConnection() async throws {
        let url = try await url { _ in [] }
        let request = Task { try await NostrRelay(url: url).events(RelayFilter(kinds: [7]), signedIn: nil) }
        try await wait("the request") { self.relay?.heard.count == 1 }

        request.cancel()

        try await wait("the end of the connection") { self.relay?.open == 0 }
        _ = await request.result
    }

    func testARelayThatIsNotThereFailsAtOnce() async throws {
        let url = try await url { _ in [] }
        relay?.stop()
        try await wait("a closed port", asking: { await self.reason { _ = try await NostrRelay(url: url).events(RelayFilter(kinds: [7]), signedIn: nil) } == "127.0.0.1 cannot be reached: Connection refused." })
    }
}
