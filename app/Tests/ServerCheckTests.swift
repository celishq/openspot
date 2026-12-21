@testable import OpenspotCore
import XCTest

@MainActor
final class ServerCheckTests: XCTestCase {
    private let host = "\(UUID().uuidString.lowercased()).example.com"
    private let fetch = Fetch(configuration: FakeWeb.configuration, wait: 30, api: ListedServer.production.offer.api)

    private func answer(_ status: Int, _ body: String) {
        FakeWeb.answers.withLock { $0["https://\(host)/.well-known/openspot.json"] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func draft() -> ServerDraft {
        ServerDraft { [fetch] address in await ServerCheck.read(address, through: fetch) }
    }

    func testAServerThatAnswersItsFileTellsWhatItOffers() async throws {
        answer(200, #"{"store":{"relay":"wss://relay.example.com","blossom":"https://blossom.example.com"},"handles":"example.com"}"#)
        let check = await ServerCheck.read(try XCTUnwrap(ServerAddress(host)), through: fetch)

        XCTAssertEqual(check, .answered(ServerOffer(store: StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com"), handles: "example.com")))
        XCTAssertEqual(check.remark(of: host), Remark("\(host) answers", symbol: "checkmark.circle.fill", tone: .good))
    }

    func testAServerThatDoesNotAnswerSaysWhereItAsked() async throws {
        answer(0, "")
        let check = await ServerCheck.read(try XCTUnwrap(ServerAddress(host)), through: fetch)

        XCTAssertEqual(check.remark(of: host).text, "Nothing answers at https://\(host). Is the server running?")
        XCTAssertFalse(check.answers)
    }

    func testAnAnswerWithNoServerFileSaysSo() async throws {
        answer(404, "Not found")
        let check = await ServerCheck.read(try XCTUnwrap(ServerAddress(host)), through: fetch)

        XCTAssertEqual(check.remark(of: host).text, "\(host) answers, but doesn't say what it offers. Type its addresses below.")
    }

    func testAddWaitsUntilTheCheckPasses() async {
        answer(200, #"{"handles":"example.com"}"#)
        let draft = draft()
        draft.type(host)
        let before = draft.canAdd
        await draft.checkAddress()

        XCTAssertFalse(before)
        XCTAssertTrue(draft.canAdd)
        XCTAssertEqual(draft.server, ListedServer(address: host, offer: ServerOffer(handles: "example.com")))
    }

    func testAServerWithNoFileIsAddedFromItsSeparateAddresses() async {
        answer(0, "")
        let draft = draft()
        draft.type(host)
        await draft.checkAddress()
        let silent = draft.canAdd
        draft.type(relay: "relay.example.com")
        draft.type(blossom: "blossom.example.com")

        XCTAssertFalse(silent)
        XCTAssertTrue(draft.canAdd)
        XCTAssertEqual(draft.server?.offer, ServerOffer(store: StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com")))
    }

    func testACheckOfAnAddressTypedOverIsDropped() async {
        answer(200, #"{"handles":"example.com"}"#)
        let draft = draft()
        draft.type(host)
        await draft.checkAddress()
        draft.type("other.example.com")

        XCTAssertNil(draft.check)
        XCTAssertFalse(draft.canAdd)
    }
}
