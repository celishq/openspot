import XCTest
@testable import OpenspotCore

@MainActor
final class SpotStarterTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-starter-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testEachStarterLoadsAndPassesTheCheck() async throws {
        for starter in SpotStarter.allCases {
            let place = folder.appendingPathComponent(starter.rawValue)

            let file = try starter.write(name: "Weather today", in: place)

            let faults = await SpotCheck(folder: SpotsFolder(url: place)).faults()
            XCTAssertEqual(faults, [], "\(starter)")
            let spot = try XCTUnwrap(SpotsFolder(url: place).scan().spots.first, "\(starter)")
            XCTAssertEqual(spot.id, "weather-today")
            XCTAssertEqual(spot.name, "Weather today")
            XCTAssertEqual(file.lastPathComponent, "weather-today.sh")
        }
    }

    func testEachStarterDescribesItsSpotInSpotTomlAndItsScriptHoldsNoHeader() throws {
        for starter in SpotStarter.allCases {
            let place = folder.appendingPathComponent(starter.rawValue)

            let file = try starter.write(name: "Say \"hi\"", in: place)

            let manifest = try ConfigDocument(text: String(contentsOf: file.deletingLastPathComponent().appendingPathComponent("spot.toml"), encoding: .utf8))
            let script = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            XCTAssertEqual(manifest.values["title"], .string("Say \"hi\""), "\(starter)")
            XCTAssertEqual(manifest.values["icon"], .string(starter.symbol), "\(starter)")
            XCTAssertEqual(manifest.values["main"], .string("say-hi.sh"), "\(starter)")
            XCTAssertEqual(script.first, "#!/bin/sh", "\(starter)")
            XCTAssertFalse(script.dropFirst().contains { $0.hasPrefix("#") }, "\(starter)")
        }
    }

    func testAPickOfTheListStarterReadsAKeyOfItsRow() async throws {
        _ = try SpotStarter.list.write(name: "Weather", in: folder)
        let tools = try temporaryFolder()
        let said = tools.appendingPathComponent("said")
        try "#!/bin/sh\nprintf '%s\\n' \"$*\" > '\(said.path)'\n".writeScript(to: tools.appendingPathComponent("openspot"))
        let spot = try XCTUnwrap(SpotsFolder(url: folder).scan().spots.first)
        let rows = try await spot.answer(ScriptEntry.show.name, timeout: 10).items

        _ = try await TestEnvironment.with(["PATH": "\(tools.path):/usr/bin:/bin"]) {
            let row = try XCTUnwrap(rows.last)
            let message = ScriptEntry.press.message([row.run], then: row.carried)
            return try await spot.answer(message.handler, input: message.text, timeout: 10)
        }

        XCTAssertEqual(rows.map(\.run), ["first", "second"])
        XCTAssertEqual(try String(contentsOf: said, encoding: .utf8), "notify You picked the item that says: Hello again\n")
    }

    func testTheButtonStarterIsOneCommandThatReturnRuns() throws {
        _ = try SpotStarter.button.write(name: "Weather today", in: folder)

        let spot = try XCTUnwrap(SpotsFolder(url: folder).scan().spots.first)

        XCTAssertEqual(spot.mainAct, .command("run"))
        XCTAssertFalse(spot.hasSheet)
        XCTAssertEqual(spot.commands.map(\.title), ["Weather today"])
    }

    func testANameThatAnotherSpotHasIsRefused() throws {
        _ = try SpotStarter.button.write(name: "Weather", in: folder)

        XCTAssertThrowsError(try SpotStarter.list.write(name: "weather", in: folder)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "A spot called weather already exists. Choose another name.")
        }
    }

    func testANameNeedsALetterOrADigit() {
        XCTAssertThrowsError(try SpotStarter.button.write(name: "!!", in: folder)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "Use letters or digits in the name.")
        }
    }
}
