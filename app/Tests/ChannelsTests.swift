import XCTest
@testable import OpenspotCore

@MainActor
final class ChannelsTests: XCTestCase, FolderCase {
    var folder: URL!
    private var inbox: FakeInbox!
    private var channels: Channels!

    override func setUp() async throws {
        folder = try temporaryFolder()
        inbox = try FakeInbox()
        try await wait("the inbox") { self.inbox.server != nil }
        channels = Channels(store: ChannelStore(own: folder), file: folder.appendingPathComponent("open.json"), clock: RunClock())
    }

    override func tearDown() async throws {
        channels.stop()
        inbox.stop()
    }

    private func heard(kind: Int) -> [NostrEvent] {
        inbox.heard(kind: kind)
    }

    private func addedChannel() async throws -> Channel {
        let channel = try await channels.add(named: "Codes", server: XCTUnwrap(inbox.server), keep: 600)
        try await wait("the line") { self.channels.connected.contains(channel.id) }
        return channel
    }

    private func bring(_ text: String, from sender: AccountKey, to channel: Channel, expires: Date = Date().addingTimeInterval(600)) throws -> NostrEvent {
        try inbox.bring(text, from: sender, to: channel, expires: expires)
    }

    func testAMessageReachesItsTakerAndThenLeavesTheServer() async throws {
        let channel = try await addedChannel()
        var taken: [ChannelMessage] = []
        channels.deliver = { taken.append($0); return true }
        let sender = try AccountKey.random()
        let gift = try bring("Your code is 482913", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the message") { !taken.isEmpty }
        XCTAssertEqual(taken.map(\.text), ["Your code is 482913"])
        XCTAssertEqual(taken.first?.id, sender.publicKey)
        XCTAssertEqual(taken.first?.channelName, "Codes")
        XCTAssertEqual(taken.first?.value(of: "subject"), "Sign in")
        try await wait("the drop") { self.heard(kind: 5).contains { $0.value(of: "e") == gift.id } }
        channels.take(.wake)
        try await wait("a second drop") { self.heard(kind: 5).count == 2 }
        XCTAssertEqual(taken.count, 1)
    }

    func testAChannelIsOnTheServerBeforeItsAddressIsGiven() async throws {
        let channel = try await channels.add(named: "Codes", server: XCTUnwrap(inbox.server), keep: 600)
        let card = try XCTUnwrap(heard(kind: 30078).first)
        XCTAssertEqual(card.publicKey, channel.key.publicKey)
        XCTAssertEqual(card.value(of: "keep"), "600")
    }

    func testAServerThatIsAwayMakesNoChannel() async throws {
        do {
            _ = try await channels.add(named: "Codes", server: "http://localhost:1")
            XCTFail("the channel was made")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason.hasPrefix("Openspot made no channel"), true)
        }
        XCTAssertEqual(channels.all, [])
    }

    func testAMessageThatNoSpotTakesStaysOnTheServerUntilOneDoes() async throws {
        let channel = try await addedChannel()
        var offers = 0
        var isTaken = false
        channels.deliver = { _ in offers += 1; return isTaken }
        _ = try bring("Hello", from: .random(), to: channel)
        channels.take(.wake)
        try await wait("the first offer") { offers == 1 }
        XCTAssertEqual(heard(kind: 5), [])
        isTaken = true
        channels.take(.takers)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        XCTAssertEqual(offers, 2)
    }

    func testAnExpiredMessageReachesNoSpot() async throws {
        let channel = try await addedChannel()
        var offers = 0
        channels.deliver = { _ in offers += 1; return true }
        _ = try bring("Old", from: .random(), to: channel, expires: Date().addingTimeInterval(-1))
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        XCTAssertEqual(offers, 0)
    }

    func testAnAnswerIsAGiftToTheSenderThatNamesTheMessage() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in true }
        let sender = try AccountKey.random()
        let gift = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        try await channels.answer(sender.publicKey, with: "button=approve", among: [channel.id])
        let answer = try XCTUnwrap(heard(kind: 1059).first)
        XCTAssertEqual(answer.value(of: "e"), gift.id)
        XCTAssertEqual(try Gift(event: answer).opened(by: sender).content, "button=approve")
    }

    func testAnAnswerThatComesTooLateSaysWhy() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in true }
        let sender = try AccountKey.random()
        _ = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        inbox.refuse("blocked: answered")
        do {
            try await channels.answer(sender.publicKey, with: "button=approve")
            XCTFail("the answer was taken")
        } catch {
            XCTAssertEqual(error.localizedDescription, "The message has its answer already.")
        }
    }

    func testASpotAnswersOnlyAMessageOfItsOwnChannels() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in true }
        let sender = try AccountKey.random()
        _ = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        do {
            try await channels.answer(sender.publicKey, with: "yes", among: [])
            XCTFail("the answer was taken")
        } catch {}
        XCTAssertEqual(heard(kind: 1059), [])
    }

    func testAChannelKeepsItsAddressOverALaunchAndGoesWhenRemoved() async throws {
        let channel = try await addedChannel()
        try channels.change(channel.id, name: "Sign-in codes", keep: 900)
        let again = Channels(store: ChannelStore(own: folder), file: nil, clock: RunClock())
        try again.start()
        XCTAssertEqual(again.all.map(\.id), [channel.id])
        XCTAssertEqual(again.all.map(\.name), ["Sign-in codes"])
        again.stop()
        try channels.remove(channel.id)
        try await wait("the vanish") { self.heard(kind: 62).count == 1 }
        XCTAssertEqual(try ChannelStore(own: folder).read(), [])
    }
}
