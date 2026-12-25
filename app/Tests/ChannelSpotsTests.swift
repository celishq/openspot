import XCTest
@testable import OpenspotCore

@MainActor
final class ChannelSpotsTests: PanelCase {
    private let address = String(repeating: "y", count: 52)
    private let toml = """
    [settings]
    channels = { type = "[channel]", title = "Channels" }

    [on]
    "openspot.channel.message" = true
    "openspot.channel.remove" = true
    """

    private func addSpot(_ name: String, toml: String? = nil, picks: Bool = true) throws {
        try TestSpot(toml: toml ?? self.toml, body: "in=$(cat); [ \"$1\" = show ] || printf '%s|%s|%s\\n' \"$1\" \"$(printf '%s\\n' \"$in\" | \(TestSpot.input("value")))\" \"$(printf '%s\\n' \"$in\" | \(TestSpot.input("channel")))\" >> '\(folder.path)/\(name).log'").write(to: spots.spotFile(name))
        if picks { _ = try model.files.config.change { $0.set(setting: "channels", of: name, to: self.address) } }
    }

    private func message(_ text: String, kind: Int = 14) -> ChannelMessage {
        ChannelMessage(GiftMessage(id: "1", kind: kind, sender: "s1", createdAt: 1_800_000_000, tags: [], content: text), version: "v1", in: address, named: "Codes")
    }

    private func review(_ names: String...) {
        names.forEach { model.runs.allowSchedule(of: $0) }
    }

    func testEachSpotThatPickedTheChannelGetsTheMessage() async throws {
        try addSpot("one")
        try addSpot("two")
        try addSpot("other", picks: false)
        await model.reload()
        review("one", "two", "other")
        let delivery = try XCTUnwrap(model.runs.deliver(message("Your code is 482913")))
        let isTaken = await delivery.value
        XCTAssertTrue(isTaken)
        try await wait("both runs") { !self.log("one.log").isEmpty && !self.log("two.log").isEmpty }
        XCTAssertEqual(log("one.log"), ["openspot.channel.message|Your code is 482913|Codes"])
        XCTAssertEqual(log("two.log"), log("one.log"))
        XCTAssertEqual(log("other.log"), [])
    }

    func testAMessageThatNoSpotPickedIsNotTaken() async throws {
        try addSpot("other", picks: false)
        await model.reload()
        XCTAssertNil(model.runs.deliver(message("Hello")))
    }

    func testASpotThatLoadsLaterIsOfferedWhatWaits() async throws {
        var offers = 0
        model.runs.onChannelChange = { _ in offers += 1 }
        try addSpot("late")
        await model.reload()
        XCTAssertGreaterThan(offers, 0)
    }

    func testAMessageThatASenderTookBackComesAsItsOwnEvent() async throws {
        try addSpot("one")
        await model.reload()
        review("one")
        XCTAssertNotNil(model.runs.deliver(message("", kind: 5)))
        try await wait("the run") { !self.log("one.log").isEmpty }
        XCTAssertEqual(log("one.log"), ["openspot.channel.remove||Codes"])
    }

    func testTheRunLogHoldsNoTextOfAMessage() async throws {
        try addSpot("one")
        await model.reload()
        review("one")
        var records: [CallLog.Record] = []
        model.runs.onCall = { records.append($0) }
        XCTAssertNotNil(model.runs.deliver(message("482913")))
        try await wait("the record") { records.contains { $0.arguments == ["openspot.channel.message"] } }
        let record = try XCTUnwrap(records.first { $0.arguments == ["openspot.channel.message"] })
        XCTAssertNil(record.input)
        XCTAssertEqual(record.frames, [])
    }

    func testTheRunLogHoldsNoFrameOfASpotThatTakesChannels() async throws {
        try TestSpot(toml: toml + "\n\"openspot.panel.open\" = true\n", body: "echo frame=; echo title=482913; echo 482913 >&2").write(to: spots.spotFile("one"))
        var records: [CallLog.Record] = []
        model.runs.onCall = { records.append($0) }
        await model.reload()
        model.panelWillShow()
        try await wait("the record of a show") { records.contains { $0.arguments.first == "show" } }
        XCTAssertFalse(records.contains { !$0.frames.isEmpty || $0.input != nil || !$0.errors.isEmpty })
    }

    func testOnlyThePersonPicksTheChannelsOfASpot() async throws {
        try addSpot("one", toml: toml + "\n[actions.go]\ntitle = 'Go'\n", picks: false)
        await model.reload()
        let spot = try XCTUnwrap(model.runsByID["one"]?.spot)
        XCTAssertEqual(spot.settings.first?.parameter.type, ValueType.channels)
        XCTAssertFalse(ValueType.channels.accepts("482913"))
        XCTAssertTrue(ValueType.channels.accepts(address))
    }

    func testAPressOfASpotMakesAChannelThatItTakes() async throws {
        let inbox = try FakeInbox()
        defer { inbox.stop() }
        try await wait("the inbox") { inbox.server != nil }
        try addSpot("one", picks: false)
        await model.reload()
        let spot = try XCTUnwrap(model.runsByID["one"]?.spot)

        let channel = try await model.addChannel(named: "Codes", server: XCTUnwrap(inbox.server), keep: 600, for: spot)

        XCTAssertEqual(model.files.config.read().setting("channels", of: "one"), channel.id)
        XCTAssertEqual(channel.block, "item=\(channel.id)\ntitle=Codes\nweb=\(channel.webAddress)\nkeep=600\n")
    }

    func testOnlyAPressLetsASpotAddAChannel() async throws {
        try addSpot("one", picks: false)
        await model.reload()
        let spot = try XCTUnwrap(model.runsByID["one"]?.spot)
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        let request = CommandRequest(arguments: ["channel", "add", "Codes"], folder: folder.path)
        func isAllowed(isByPerson: Bool, _ words: [String]) throws -> Bool {
            var asked = CommandRequest(arguments: words, folder: folder.path)
            let caller = SpotCaller(spot: spot)
            caller.attach(nil, as: SpotCaller.Request(isByPerson: isByPerson, message: Message("go")))
            asked.caller = caller
            return try !api.admit(XCTUnwrap(api.call(of: asked)), request: asked).isFault
        }

        XCTAssertTrue(try isAllowed(isByPerson: true, request.arguments))
        XCTAssertFalse(try isAllowed(isByPerson: false, request.arguments))
        XCTAssertFalse(try isAllowed(isByPerson: true, ["channel", "remove", address]))
    }
}
