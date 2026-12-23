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
        channels.deliver = { taken.append($0); return Task { true } }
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
        channels.deliver = { _ in offers += 1; return isTaken ? Task { true } : nil }
        _ = try bring("Hello", from: .random(), to: channel)
        channels.take(.wake)
        try await wait("the first offer") { offers == 1 }
        XCTAssertEqual(heard(kind: 5), [])
        isTaken = true
        channels.take(.takers)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        XCTAssertEqual(offers, 2)
    }

    func testAMessageWhoseRunStoppedStaysOnTheServerAndComesAgain() async throws {
        let channel = try await addedChannel()
        let sender = try AccountKey.random()
        var offers = 0
        channels.deliver = { _ in
            offers += 1
            let isTaken = offers > 1
            return Task { isTaken }
        }
        _ = try bring("Hello", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the first offer") { offers == 1 }
        try await wait("the end of the first run") {
            self.channels.take(.takers)
            return offers == 2
        }
        try await wait("the drop") { !self.heard(kind: 5).isEmpty }
        XCTAssertEqual(offers, 2)
    }

    func testAMessageIsNotKeptAsTakenBeforeItsRunEnds() async throws {
        let channel = try await addedChannel()
        let (ends, feed) = AsyncStream.makeStream(of: Void.self)
        var offers = 0
        channels.deliver = { _ in offers += 1; return Task { for await _ in ends { return true }; return false } }
        _ = try bring("Hello", from: .random(), to: channel)
        channels.take(.wake)
        try await wait("the offer") { offers == 1 }
        let again = Channels(store: ChannelStore(own: folder), file: folder.appendingPathComponent("open.json"), clock: RunClock())
        var laterOffers = 0
        again.deliver = { _ in laterOffers += 1; return Task { true } }
        try again.start()
        try await wait("the offer after a launch") { laterOffers == 1 }
        again.stop()
        feed.yield()
        feed.finish()
    }

    func testAnAnswerToEarlierWordsFails() async throws {
        let channel = try await addedChannel()
        var versions: [String] = []
        channels.deliver = { versions.append($0.version); return Task { true } }
        let sender = try AccountKey.random()
        _ = try bring("Deploy 412?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the first words") { versions.count == 1 }
        _ = try bring("Deploy 413?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the new words") { versions.count >= 2 }
        do {
            try channels.answer(sender.publicKey, version: versions[0], with: "button=approve")
            XCTFail("the answer was taken")
        } catch {
            XCTAssertEqual(error as? ChannelRefusal, ChannelRefusal("changed"))
        }
        XCTAssertEqual(heard(kind: 1059), [])
    }

    private func answeredAway(_ text: String, isQuiet: Bool = false, waitsUntil: Date? = nil) throws -> (channel: Channel, sender: AccountKey) {
        let sender = try AccountKey.random()
        let channel = Channel(key: try .random(), name: "CI", server: "http://localhost:1", keep: 600)
        try ChannelStore(own: folder).keep(channel)
        openFile.write([sender.publicKey: OpenMessage(channel: channel.id, version: "v1", until: Date().addingTimeInterval(600), waitsUntil: waitsUntil)])
        try channels.start()
        try channels.answer(sender.publicKey, version: "v1", with: text, isQuiet: isQuiet)
        channels.stop()
        return (channel, sender)
    }

    private func reached(_ channel: Channel) throws -> Channels {
        try ChannelStore(own: folder).keep(Channel(key: channel.key, name: channel.name, server: XCTUnwrap(inbox.server), keep: 600))
        return Channels(store: ChannelStore(own: folder), file: folder.appendingPathComponent("open.json"), clock: RunClock())
    }

    func testAnAnswerThatCannotReachTheServerWaitsLockedAndGoesAfterALaunch() async throws {
        let (channel, sender) = try answeredAway("button=approve")
        XCTAssertFalse(try String(contentsOf: folder.appendingPathComponent("open.json"), encoding: .utf8).contains("approve"))
        let again = try reached(channel)
        try again.start()
        try await wait("the answer") { !self.heard(kind: 1059).isEmpty }
        let answer = try XCTUnwrap(heard(kind: 1059).first)
        XCTAssertEqual(try Gift(event: answer).opened(by: sender).content, "button=approve")
        try await wait("the empty outbox") { try !self.keepsAnswer() }
        again.stop()
    }

    func testAnAnswerThatWaitedAndComesTooLateTellsThePerson() async throws {
        let (channel, _) = try answeredAway("button=approve")
        let again = try reached(channel)
        var lost: [String] = []
        again.onLostAnswer = { lost.append("\($0): \($1)") }
        inbox.refuse("blocked: removed")
        try again.start()
        try await wait("the words") { lost == ["CI: Its sender took the message back."] }
        again.stop()
    }

    func testAnAnswerThatWaitedWhileItsMessageChangedTellsThePersonOnce() async throws {
        let (channel, sender) = try answeredAway("button=approve")
        let again = try reached(channel)
        var lost: [String] = []
        again.onLostAnswer = { lost.append("\($0): \($1)") }
        again.deliver = { _ in Task { true } }
        inbox.refuse("blocked: changed")
        _ = try bring("Promote build 413?", from: sender, to: channel)
        try again.start()
        try await wait("the new words") { self.heard(kind: 5).count == 1 }
        XCTAssertEqual(lost, ["CI: The message changed since, so its answer is out of date."])
        again.stop()
    }

    func testAQuietAnswerThatComesTooLateTellsNobody() async throws {
        let (channel, sender) = try answeredAway("status=closed", isQuiet: true)
        let again = try reached(channel)
        var lost: [String] = []
        again.onLostAnswer = { lost.append("\($0): \($1)") }
        inbox.refuse("blocked: timeout")
        try again.start()
        try await wait("the empty outbox") { try !self.keepsAnswer() }
        XCTAssertEqual(lost, [])
        XCTAssertThrowsError(try again.answer(sender.publicKey, with: "status=closed")) { XCTAssertEqual($0 as? ChannelRefusal, ChannelRefusal("answered")) }
        again.stop()
    }

    func testAnAnswerIsLostOnceItsSenderStoppedWaiting() async throws {
        let (channel, _) = try answeredAway("button=approve", waitsUntil: Date().addingTimeInterval(-1))
        let again = try reached(channel)
        var lost: [String] = []
        again.onLostAnswer = { lost.append("\($0): \($1)") }
        try again.start()
        try await wait("the words") { lost == ["CI: The message's time ran out."] }
        XCTAssertEqual(heard(kind: 1059), [])
        again.stop()
    }

    private var openFile: KeptFile<[String: OpenMessage]> {
        KeptFile(url: folder.appendingPathComponent("open.json"))
    }

    private func keepsAnswer() throws -> Bool {
        try String(contentsOf: folder.appendingPathComponent("open.json"), encoding: .utf8).contains("\"answer\"")
    }


    func testAChannelRemovedWhileTheServerIsAwayGoesAfterALaunch() async throws {
        let store = ChannelStore(own: folder)
        let channel = Channel(key: try .random(), name: "Codes", server: try XCTUnwrap(inbox.server), keep: 600)
        try store.keep(channel)
        try store.markRemoved(channel.id)
        XCTAssertEqual(try store.read(), [])

        try channels.start()

        XCTAssertEqual(channels.all, [])
        try await wait("the vanish") { self.heard(kind: 62).count == 1 }
        try await wait("the empty store") { (try? ChannelStore(own: self.folder).removed())?.isEmpty == true }
    }

    func testAChannelThatComesBackAtOnceStays() async throws {
        let channel = try await addedChannel()
        try channels.remove(channel.id)
        try channels.bring(back: channel)
        try await wait("the line") { self.channels.connected.contains(channel.id) }
        XCTAssertEqual(try ChannelStore(own: folder).read().map(\.id), [channel.id])
        XCTAssertEqual(try ChannelStore(own: folder).removed(), [])
    }

    func testAnEmailAddressNamesTheChannelAndFitsAMailServer() throws {
        let channel = Channel(key: try .random(), name: "Codes", server: "https://api.openspot.sh")
        let address = channel.mailAddress(at: "c@in.openspot.sh")
        XCTAssertEqual(address, "c+\(channel.id)@in.openspot.sh")
        XCTAssertLessThanOrEqual(address.split(separator: "@")[0].count, 64)
    }

    func testAnExpiredMessageReachesNoSpot() async throws {
        let channel = try await addedChannel()
        var offers = 0
        channels.deliver = { _ in offers += 1; return Task { true } }
        _ = try bring("Old", from: .random(), to: channel, expires: Date().addingTimeInterval(-1))
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        XCTAssertEqual(offers, 0)
    }

    func testAnAnswerIsAGiftToTheSenderThatNamesTheMessage() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in Task { true } }
        let sender = try AccountKey.random()
        let gift = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        try channels.answer(sender.publicKey, with: "button=approve", among: [channel.id])
        try await wait("the answer") { !self.heard(kind: 1059).isEmpty }
        let answer = try XCTUnwrap(heard(kind: 1059).first)
        XCTAssertEqual(answer.value(of: "e"), gift.id)
        XCTAssertEqual(try Gift(event: answer).opened(by: sender).content, "button=approve")
    }

    func testAnAnswerGoesOnTheOpenLineOfItsChannel() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in Task { true } }
        let sender = try AccountKey.random()
        _ = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        let opened = inbox.opened
        try channels.answer(sender.publicKey, with: "button=approve")
        try await wait("the empty outbox") { try !self.keepsAnswer() }
        XCTAssertEqual(heard(kind: 1059).count, 1)
        XCTAssertEqual(inbox.opened, opened)
    }

    func testAnAnswerWhoseTimeRunsOutWhileTheServerIsAwayTellsThePerson() async throws {
        _ = try answeredAway("button=approve", waitsUntil: Date().addingTimeInterval(-1))
        let again = Channels(store: ChannelStore(own: folder), file: folder.appendingPathComponent("open.json"), clock: RunClock())
        var lost: [String] = []
        again.onLostAnswer = { lost.append("\($0): \($1)") }
        try again.start()
        try await wait("the words") { lost == ["CI: The message's time ran out."] }
        again.stop()
    }

    func testALineThatAnswersNoPingConnectsAgain() async throws {
        let clock = FakeClock()
        channels = Channels(store: ChannelStore(own: folder), file: nil, clock: clock.value)
        let channel = try await addedChannel()
        try await wait("the pause before a ping") { clock.isSleeping(for: 50) }
        clock.advance(by: 50)
        try await wait("the pause after its pong") { self.inbox.pings() == 1 && clock.isSleeping(for: 50) && !clock.isSleeping(for: 10) }
        XCTAssertTrue(channels.connected.contains(channel.id))

        inbox.goSilent(true)
        clock.advance(by: 50)
        try await wait("the wait for a pong") { self.inbox.pings() == 2 && clock.isSleeping(for: 10) }
        clock.advance(by: 10)
        try await wait("the end of the line") { !self.channels.connected.contains(channel.id) }

        inbox.goSilent(false)
        try await wait("the pause before the next line") { clock.isSleeping(for: 1) || clock.isSleeping(for: 2) }
        clock.advance(by: 2)
        try await wait("the next line") { self.channels.connected.contains(channel.id) }
    }

    func testAnAnswerThatComesTooLateSaysWhy() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in Task { true } }
        let sender = try AccountKey.random()
        _ = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        inbox.refuse("blocked: answered")
        var lost: [String] = []
        channels.onLostAnswer = { lost.append("\($0): \($1)") }
        try channels.answer(sender.publicKey, with: "button=approve")
        try await wait("the words") { lost == ["\(channel.name): The message has its answer already."] }
    }

    func testASpotAnswersOnlyAMessageOfItsOwnChannels() async throws {
        let channel = try await addedChannel()
        channels.deliver = { _ in Task { true } }
        let sender = try AccountKey.random()
        _ = try bring("Deploy?", from: sender, to: channel)
        channels.take(.wake)
        try await wait("the drop") { self.heard(kind: 5).count == 1 }
        do {
            try channels.answer(sender.publicKey, with: "yes", among: [])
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
