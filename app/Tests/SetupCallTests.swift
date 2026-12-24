import XCTest
@testable import OpenspotCore

@MainActor
final class SetupCallTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override func launch() {
        super.launch()
        takeCalls()
    }

    override func setUp() async throws {
        try await super.setUp()
        for name in ["agenda", "rss"] {
            try script(name, toml: "title = '\(name.capitalized)'\nuses = { timer = '' }\n\n[actions.wake]\ninputs.value = 'text'", "cat >/dev/null; [ \"$1\" = wake ] && echo woke >> '\(folder.path)/\(name).log'; exit 0")
        }
        await model.reload()
    }

    @discardableResult
    private func call(_ words: String..., as spot: String? = nil) async throws -> CommandAnswer {
        let caller = try spot.map { SpotCaller(spot: try XCTUnwrap(model.runsByID[$0]?.spot)) }
        return try await XCTUnwrap(XCTUnwrap(model.runs.api).work(for: CommandRequest(arguments: words, folder: folder.path, caller: caller)))()
    }

    private func woke(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent("\(name).log").path)
    }

    func testTheCommandsMakeListRenameUseAndDeleteASetup() async throws {
        let none = try await call("setup", "list")
        let made = try await call("setup", "new", "Work")
        let list = try await call("setup", "list")
        let renamed = try await call("setup", "rename", "Work", "Office")
        let kept = try await call("setup", "delete", "Office")
        let used = try await call("setup", "use", "main")
        let json = try await call("setup", "list", "--json")

        XCTAssertEqual(none, CommandAnswer())
        XCTAssertEqual(made.output, "Made the setup Work, and switched to it.\n", made.errors)
        XCTAssertEqual(list.output, "item=Main\n\nitem=Work\nused=true\n\n")
        XCTAssertEqual(renamed.output, "Renamed the setup Work to Office.\n", renamed.errors)
        XCTAssertEqual(kept.code, 1)
        XCTAssertEqual(used.output, "Switched to the setup Main.\n", used.errors)
        XCTAssertTrue(json.output.contains(#""used":true"#), json.output)
    }

    func testASwitchTurnsOffTheSpotsThatTheSetupDoesNotName() async throws {
        try await call("setup", "new", "Work", "--empty")
        XCTAssertNil(model.runsByID["agenda"])
        XCTAssertFalse(model.entries.contains { $0.id == "rss" })

        try await call("setup", "use", "Main")

        XCTAssertNotNil(model.runsByID["agenda"])
        XCTAssertTrue(model.entries.contains { $0.id == "rss" })
    }

    func testATimerOfASpotThatIsOffWaitsForItsSetup() async throws {
        let time = ISO8601DateFormatter().string(from: clock.time.addingTimeInterval(60))
        let added = try await call("timer", "add", time, "wake", "value=x", as: "agenda")
        XCTAssertEqual(added.code, 0, added.errors)

        try await call("setup", "new", "Home", "--empty")
        XCTAssertEqual(model.toasts.front?.note.words, "1 timer waits in Main until you switch back.")
        clock.advance(by: 120)
        XCTAssertEqual(model.runs.timers(of: "agenda").count, 1)
        XCTAssertFalse(woke("agenda"))

        try await call("setup", "use", "Main")
        try await wait("the held timer runs") { self.woke("agenda") }
        XCTAssertEqual(model.runs.timers(of: "agenda").count, 0)
    }

    func testASpotThatShipsOffAndIsOnInOneSetupStopsLikeAnyOther() async throws {
        try script("clip", toml: "title = 'Clip'\nenabled = false\nuses = { timer = '' }\n\n[actions.wake]", "cat >/dev/null; [ \"$1\" = wake ] && exec sleep 60; exit 0")
        try await call("setup", "new", "Work")
        try await call("setting", "set", "--spot", "clip", "enabled", "true")
        try await wait("Clip is on") { self.model.runsByID["clip"] != nil }
        let time = ISO8601DateFormatter().string(from: clock.time.addingTimeInterval(60))
        try await call("timer", "add", time, "wake", as: "clip")
        model.runs.byID["clip"]?.trigger(Message("wake"), key: "wake")
        try await wait("Clip runs") { self.model.runs.openWork["clip"] != nil }

        let held = try await call("setup", "use", "Main")
        XCTAssertTrue(held.errors.contains("Clip is running"), held.errors)

        try await call("setup", "use", "Main", "--yes")
        XCTAssertNil(model.runsByID["clip"])
        XCTAssertEqual(model.toasts.front?.note.words, "1 timer waits in Work until you switch back.")
        try await wait("Clip ends") { self.model.runs.openWork["clip"] == nil }
    }

    func testASpotWhoseSettingsDifferStartsAgainWithNoCache() async throws {
        try await call("setup", "new", "Work")
        try model.files.config.change { $0.set(setting: "calendar", of: "agenda", to: "work") }
        for name in ["agenda", "rss"] { try model.runs.cache.keep("old", as: "events", of: name) }
        let agenda = try XCTUnwrap(model.runsByID["agenda"])
        let rss = try XCTUnwrap(model.runsByID["rss"])

        try await call("setup", "use", "Main")

        XCTAssertNil(model.runs.cache.read("events", of: "agenda"))
        XCTAssertEqual(model.runs.cache.read("events", of: "rss")?.value, "old")
        XCTAssertFalse(model.runsByID["agenda"] === agenda)
        XCTAssertTrue(model.runsByID["rss"] === rss)
    }

    func testASpotThatWaitsForAnAnswerHoldsTheSwitchAndSaysSo() async throws {
        try script("asks", toml: "title = 'Asks'\n\n[actions.ask]\ntimeout = '1h'", "cat >/dev/null; [ \"$1\" = ask ] && exec sleep 60; exit 0")
        await model.reload()
        model.runs.byID["asks"]?.trigger(Message("ask"), key: "ask")
        try await wait("the ask") { self.model.runs.openWork["asks"]?.waits == true }

        let held = try await call("setup", "new", "Home", "--empty")
        XCTAssertTrue(held.errors.contains("Asks waits for your answer, and the switch stops it."), held.errors)

        try await call("setup", "new", "Home", "--empty", "--yes")
        try await wait("the ask ends") { self.model.runs.openWork["asks"] == nil }
    }

    func testARunningSpotHoldsTheSwitchUntilThePersonSaysYes() async throws {
        try script("mic", toml: "title = 'Mic'\n\n[actions.record]\ntitle = 'Record'", "cat >/dev/null; [ \"$1\" = record ] && exec sleep 60; exit 0")
        await model.reload()
        model.runs.byID["mic"]?.trigger(Message("record"), key: "record")
        try await wait("the recording") { self.model.runs.openWork["mic"] != nil }

        let held = try await call("setup", "new", "Home", "--empty")
        XCTAssertEqual(held.code, 1)
        XCTAssertTrue(held.errors.contains("Mic is running"), held.errors)
        XCTAssertNil(model.files.config.read().setupName)

        let made = try await call("setup", "new", "Home", "--empty", "--yes")
        XCTAssertEqual(made.code, 0, made.errors)
        XCTAssertNil(model.runsByID["mic"])
        try await wait("the recording ends") { self.model.runs.openWork["mic"] == nil }
    }

    func testTheListNamesASpotOfThePanelThatIsGone() async throws {
        try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "agenda") }
        try await call("setup", "new", "Work")
        try FileManager.default.removeItem(at: spots.appendingPathComponent("agenda.spot"))

        let list = try await call("setup", "list")

        XCTAssertTrue(list.output.contains("item=Work\nused=true\nmissing=agenda\n"), list.output)
    }

    private func keepWallpapers(_ isOn: Bool = true) throws {
        _ = try model.files.config.change { $0.set(setting: "wallpaper", of: "openspot/setups", to: isOn ? "true" : nil) }
    }

    private func wall(_ picture: String?, on display: String = "A") -> Wallpaper {
        Wallpaper(display: display, picture: picture)
    }

    func testEachSetupBringsBackTheWallpaperItWasLeftWith() async throws {
        try keepWallpapers()
        host.wallpapers = [wall("/sea.jpg")]
        try await call("setup", "new", "Work", "--empty")
        XCTAssertEqual(host.wallpapers, [wall("/sea.jpg")])

        host.wallpapers = [wall("/desk.jpg")]
        try await call("setup", "use", "Main")
        XCTAssertEqual(host.wallpapers, [wall("/sea.jpg")])

        try await call("setup", "use", "Work")
        XCTAssertEqual(host.wallpapers, [wall("/desk.jpg")])
    }

    func testAWallpaperStaysThroughASwitchUntilThePersonTurnsItOn() async throws {
        host.wallpapers = [wall("/sea.jpg")]
        try await call("setup", "new", "Work", "--empty")
        host.wallpapers = [wall("/desk.jpg")]

        try await call("setup", "use", "Main")

        XCTAssertEqual(host.wallpapers, [wall("/desk.jpg")])
        XCTAssertEqual(model.files.config.read().setup.wallpapers, [])
    }

    func testAWallpaperThatCannotBeKeptLeavesTheOneOfItsDisplayAndNoOther() async throws {
        try keepWallpapers()
        host.wallpapers = [wall("/sea.jpg"), wall("/hill.jpg", on: "B")]
        try await call("setup", "new", "Work", "--empty")
        try await call("setup", "use", "Main")
        host.wallpapers = [wall(nil)]

        try await call("setup", "use", "Work")

        XCTAssertEqual(try SetupFolder(places: model.files).read("Main").wallpapers, [wall("/hill.jpg", on: "B")])
    }

    func testAWallpaperWhosePictureIsGoneSaysSo() async throws {
        try keepWallpapers()
        host.wallpapers = [wall("/sea.jpg")]
        try await call("setup", "new", "Work", "--empty")
        host.hasPictures = false

        try await call("setup", "use", "Main")

        XCTAssertEqual(model.toasts.front?.note.words, "Openspot could not bring back the wallpaper of Main. Check that its picture is still on your Mac.")
    }

    func testASharedSetupLeavesOutTheWallpaper() {
        var setup = Setup()
        setup.keep([wall("/sea.jpg")])

        XCTAssertEqual(setup.sent.wallpapers, [])
    }
}
