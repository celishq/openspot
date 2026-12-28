import XCTest
@testable import OpenspotCore

final class SoundSettingTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder(named: "sound-setting-\(UUID().uuidString.prefix(8))")
        try write("tea", settings: "sound = {}\npresets = 'text'")
        try write("quiet", settings: "presets = 'text'")
        try write("own", settings: "sound = { type = 'bool', title = 'Clicks' }")
    }

    private var environment: [String: String] {
        ["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path, "OPENSPOT_SPOTS": folder.appendingPathComponent("spots").path]
    }

    private var places: AppPlaces {
        .test(environment)
    }

    private func write(_ id: String, settings: String) throws {
        try TestSpot(toml: "title = '\(id)'\n[settings]\n\(settings)", body: "echo").write(to: folder.appendingPathComponent("spots").spotFile(id))
    }

    private func answer(_ arguments: [String], by caller: String? = nil) async throws -> CommandAnswer {
        var environment = environment
        if let caller { environment["OPENSPOT_SPOT"] = caller }
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment))
        let work = try XCTUnwrap(CommandAPI(mac: Mac(), places: places).work(for: call, request: .test(arguments, in: environment)))
        return await work()
    }

    private func rows(of spot: String) async throws -> [TextBlock] {
        TextBlock.blocks(in: try await answer(["setting", "list", "--spot", spot]).output).filter { AppSetting.perSpot($0.value("key") ?? "") != nil }
    }

    func testASoundIsNoneAMacSoundInAnyCaseOrAFileByItsFullPath() {
        XCTAssertEqual(["None", "glass", "/tmp/bell.mp3", "bell.mp3", "Bell", ""].map(Sound.init(text:)), [.silence, .system("Glass"), .file("/tmp/bell.mp3"), nil, nil, nil])
        XCTAssertEqual(Sound.file("/tmp/bell.mp3").name, "bell.mp3")
    }

    func testEachSoundOfTheMacIsOnTheMac() {
        for name in Sound.systemNames {
            XCTAssertEqual(Sound.system(name).file.map { FileManager.default.fileExists(atPath: $0.path) }, true, name)
        }
    }

    func testOpenspotStartsWithGlassOnceAndTheConfigKeepsAnotherChoice() {
        XCTAssertEqual(Config().chime.sound, .system("Glass"))
        XCTAssertEqual(Config().chime.repeats, .once)
        var config = Config()
        config.set(.sound(.silence))
        config.set(.soundRepeat(.untilClicked))

        let kept = Config(text: config.text)

        XCTAssertEqual(kept.chime.sound, .silence)
        XCTAssertEqual(kept.chime.repeats, .untilClicked)
        XCTAssertEqual(Config(text: "sound = \"Bell\"\nsound-repeat = \"Twice\"\nundo-within = 5\n").faults.map { $0.prefix(40) }, ["config.toml: undo-within is \"5 seconds\",", "config.toml: sound is the full path of a", "config.toml: sound-repeat is \"Once\" or \""])
    }

    func testASpotThatAsksForASoundHasBothRowsWithTheChoiceOfOpenspotAsTheirDefault() async throws {
        _ = try places.config.change { $0.set(.sound(.system("Ping"))) }

        let rows = try await rows(of: "tea")

        XCTAssertEqual(rows.map { $0.value("key") }, ["sound", "sound-repeat"])
        XCTAssertEqual(rows.map { $0.value("value") }, [nil, nil])
        XCTAssertEqual(rows.map { $0.value("default") }, ["Ping", "Once"])
    }

    func testASpotWithoutTheKeyHasNoRowAndAnAuthorsOwnSettingNamedSoundStays() async throws {
        let quiet = try await rows(of: "quiet")
        let own = try await rows(of: "own")

        XCTAssertEqual(quiet.count, 0)
        XCTAssertEqual(own.map { $0.value("title") }, ["Clicks"])
        XCTAssertEqual(own.map { $0.value("kind") }, ["toggle"])
    }

    func testThePersonSetsTheSoundOfASpotAndAWrongOneFails() async throws {
        let right = try await answer(["setting", "set", "--spot", "tea", "sound", "Basso"])
        let wrong = try await answer(["setting", "set", "--spot", "tea", "sound", "Bell"])
        let length = try await answer(["setting", "set", "--spot", "tea", "sound-repeat", "Twice"])

        XCTAssertEqual([right.code, wrong.code, length.code], [0, 1, 1])
        XCTAssertTrue(wrong.errors.contains("`Glass`"), wrong.errors)
        XCTAssertEqual(places.config.read().setting("sound", of: "tea"), "Basso")
    }

    func testTheRefusalOfASoundNamesThePersonWhenASpotSetsIt() {
        XCTAssertEqual(AppSetting.sound.refusal(of: "Basso", in: "tea", by: "tea"), "Only you choose the sound of tea. Open its Settings, and choose one under Notifications.")
        XCTAssertNil(AppSetting.sound.refusal(of: nil, in: "tea", by: nil))
    }

    func testTheRowsOfTheSoundAreAGroupOfTheirOwn() {
        let rows = AppSetting.perSpot.map { $0.row(of: "tea", name: "Tea", in: Config()) }
        let settings = SpotSettings(rows)

        XCTAssertEqual(settings.notifications.map(\.title), ["Sound", "Repeat"])
        XCTAssertEqual(settings.own, [])
        XCTAssertEqual(rows.map(\.defaultWord), ["Default (Glass)", "Default (Once)"])
        XCTAssertEqual(rows.map(\.isSegmented), [false, true])
        XCTAssertEqual(rows[1].segments.map(\.title), ["Default (Once)", "Once", "Until Clicked"])
        XCTAssertEqual(rows[1].segments.map(\.value), ["", "Once", "Until Clicked"])
    }
}
