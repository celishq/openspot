import XCTest
@testable import OpenspotCore

@MainActor
final class ToastSoundTests: PanelCase {
    private final class FakeVoice: ToastVoice {
        var played: [Chime] = []
        var stopped = 0

        func play(_ chime: Chime, of toast: ToastID) {
            played.append(chime)
        }

        func stop(_ toast: ToastID) {
            stopped += 1
        }
    }

    private let voice = FakeVoice()

    override func setUp() async throws {
        try await super.setUp()
        try copyClient()
        takeCalls()
        model.toasts.voice = voice
    }

    private func write(_ id: String, sound: String, settings: String) throws {
        try script(id, toml: "title = '\(id)'\n\(settings)\n[actions.ring]", """
        case "$1" in ring) '\(client.path)' notify --sound \(sound) Done 2>> '\(path("faults"))'; echo "$?" >> '\(path("codes"))' ;; esac
        """)
    }

    private func ring(_ id: String) async throws -> String? {
        let count = log("codes").count
        try XCTUnwrap(model.runsByID[id]).trigger(Message("ring"), key: "test")
        try await wait("the end of \(id)") { self.log("codes").count == count + 1 }
        return log("codes").last
    }

    private func config(app: Sound = .standard, own: String? = nil, length: String? = nil) -> Config {
        var config = Config()
        config.set(.sound(app))
        config.set(setting: "sound", of: "tea", to: own)
        config.set(setting: "sound-repeat", of: "tea", to: length)
        return config
    }

    func testTheChoiceForTheSpotWinsThenNoneOfOpenspotThenTheSoundOfTheCall() {
        let basso = SoundAsk.certain(.system("Basso"))

        XCTAssertEqual(config().chime(for: .standard, of: "tea")?.sound, .system("Glass"))
        XCTAssertEqual(config(app: .system("Ping")).chime(for: .standard, of: "tea")?.sound, .system("Ping"))
        XCTAssertEqual(config().chime(for: basso, of: "tea")?.sound, .system("Basso"))
        XCTAssertNil(config(app: .silence).chime(for: basso, of: "tea"))
        XCTAssertEqual(config(app: .silence, own: "Purr").chime(for: basso, of: "tea")?.sound, .system("Purr"))
        XCTAssertNil(config(own: "None").chime(for: basso, of: "tea"))
        XCTAssertEqual(config(length: "Until Clicked").chime(for: .standard, of: "tea")?.repeats, .untilClicked)
        XCTAssertEqual(config().chime(for: .standard, of: "tea")?.repeats, .once)
    }

    func testASoundEndsWithItsNotificationAndASilentOnePlaysNone() {
        let toasts = Toasts(clock: FakeClock().value)
        toasts.voice = voice
        toasts.add("quiet")
        XCTAssertEqual(voice.played, [])

        toasts.add("loud", chime: Chime(sound: .standard))
        XCTAssertEqual(voice.played, [Chime(sound: .standard)])
        XCTAssertEqual(voice.stopped, 0)
        toasts.press(toasts.queue[0].id)

        XCTAssertEqual(voice.stopped, 1)
        XCTAssertEqual(toasts.queue.map(\.note.words), ["quiet"])
        toasts.press(toasts.queue[0].id)
        XCTAssertEqual(voice.stopped, 1)
    }

    func testARepeatingSoundStopsAfterFiveMinutesWhileItsNotificationStays() async throws {
        let clock = FakeClock()
        let toasts = Toasts(clock: clock.value)
        toasts.voice = voice
        toasts.add("loud", lasts: 600, chime: Chime(sound: .standard, repeats: .untilClicked))
        try await wait("both ends to sleep") { clock.isSleeping(for: 300) && clock.isSleeping(for: 600) }

        clock.advance(by: 299)
        XCTAssertEqual(voice.stopped, 0)
        clock.advance(by: 1)

        try await wait("the sound to stop") { self.voice.stopped == 1 }
        XCTAssertEqual(toasts.queue.count, 1)
    }

    func testAPickInSettingsPlaysItOnceAndNonePlaysNothing() {
        let toasts = Toasts(clock: FakeClock().value)
        toasts.voice = voice

        toasts.playSample(of: .system("Ping"))
        toasts.playSample(of: .silence)

        XCTAssertEqual(voice.played, [Chime(sound: .system("Ping"))])
    }

    func testASpotThatAsksForASoundPlaysTheChosenOneANamedOneOrItsOwnFile() async throws {
        try write("tea", sound: "default", settings: "[settings]\nsound = {}")
        try write("oven", sound: "basso", settings: "[settings]\nsound = {}")
        try write("bell", sound: "bell.wav", settings: "[settings]\nsound = {}")
        let file = spots.spotFile("bell").deletingLastPathComponent().appendingPathComponent("bell.wav")
        try Data("x".utf8).write(to: file)
        _ = try model.files.config.change { $0.set(.sound(.system("Ping"))) }
        await openPanel()

        let codes = [try await ring("tea"), try await ring("oven"), try await ring("bell")]

        XCTAssertEqual(codes, ["0", "0", "0"], log("faults").joined())
        XCTAssertEqual(voice.played.map(\.sound.name), ["Ping", "Basso", "bell.wav"])
    }

    func testASpotWithoutTheKeyAndAWrongNameFailWithTheFix() async throws {
        try write("mute", sound: "default", settings: "")
        try write("tea", sound: "Bell", settings: "[settings]\nsound = {}")
        await openPanel()

        let codes = [try await ring("mute"), try await ring("tea")]

        XCTAssertEqual(codes, ["2", "2"])
        XCTAssertTrue(log("faults").first?.contains("needs `sound = {}`") == true, log("faults").joined())
        XCTAssertTrue(log("faults").last?.contains("no sound `Bell`") == true, log("faults").joined())
        XCTAssertEqual(voice.played, [])
    }
}
