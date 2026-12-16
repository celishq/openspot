import XCTest
@testable import OpenspotCore

@MainActor
final class KeyRecordingTests: XCTestCase {
    func testAFreeKeyAndKeysThatDoSomething() throws {
        let space = try XCTUnwrap(Shortcut(code: 49, modifiers: .command))
        let input = try XCTUnwrap(Shortcut(code: 49, modifiers: .control))
        let free = try XCTUnwrap(Shortcut(code: 49, modifiers: .option))
        let keys = KeyRecording()
        keys.take(TakenKeys(system: [TakenKey(shortcut: space, use: "opens Spotlight"), TakenKey(shortcut: input, use: "switches to the previous input source")]))
        XCTAssertEqual(keys.words(for: space), "⌘Space opens Spotlight.")
        XCTAssertEqual(keys.words(for: input), "⌃Space switches to the previous input source.")
        XCTAssertEqual(keys.words(for: free), "⌥Space is free.")

        keys.check(space)
        XCTAssertEqual(keys.status?.isTaken, true)
        keys.check(free)
        XCTAssertEqual(keys.status?.isTaken, false)
    }

    func testAStartClearsTheWordsThePressedKeyAndTheHeldKeys() {
        let keys = KeyRecording(status: KeyStatus(words: "old"))
        _ = keys.hold(.option)
        keys.refuse(code: 1, modifiers: [])

        keys.start()

        XCTAssertNil(keys.status)
        XCTAssertNil(keys.pressed)
        XCTAssertEqual(keys.held, [])
    }

    func testAKeyOfTheAppsIsRefused() throws {
        let keys = KeyRecording()

        keys.refuseAppKey(try XCTUnwrap(Shortcut(code: 8, modifiers: .command)))

        XCTAssertEqual(keys.status?.words, "`⌘C` belongs to apps. Hold `⌥` or `⌃` with a key.")
    }

    func testAKeyWithNoNameBesideAHeldModifierNamesTheKeysThatWork() {
        let keys = KeyRecording()

        keys.refuse(code: 122, modifiers: .option)

        XCTAssertEqual(keys.status?.words, "Openspot cannot use that key. Try a letter, a digit, a sign or an arrow.")
    }

    func testAPressedKeyIsDownUntilItsRelease() {
        let keys = KeyRecording()
        XCTAssertFalse(keys.isKeyDown)

        keys.refuse(code: 49, modifiers: [])
        XCTAssertTrue(keys.isKeyDown)
        XCTAssertEqual(keys.pressed, "Space")
        keys.release()

        XCTAssertFalse(keys.isKeyDown)
        XCTAssertEqual(keys.pressed, "Space")
    }

    func testShiftAndAKeySaysWhatItTypesInEveryApp() {
        let keys = KeyRecording()

        keys.refuse(code: 13, modifiers: .shift)
        XCTAssertEqual(keys.pressed, "W")
        XCTAssertEqual(keys.status?.words, "`⇧W` types a capital W in every app. Hold `⌃`, `⌥` or `⌘` with it.")
        keys.refuse(code: 18, modifiers: .shift)

        XCTAssertEqual(keys.status?.words, "`⇧1` types in every app. Hold `⌃`, `⌥` or `⌘` with it.")
    }

    func testAnAppThatOpensWithNoKeyHeldChangesNothing() {
        let keys = KeyRecording()

        keys.appCameToFront("Raycast")

        XCTAssertNil(keys.status)
    }
}
