import XCTest
@testable import OpenspotCore

final class AccessSpotTests: BuiltInCase {
    func testTheCalloutShowsTheSwitchLineOfTheRecord() async throws {
        try fake("openspot", "printf 'item=grant\\nspot=windows\\ntitle=Windows\\nask=Windows would like to control your Mac\\nstep=accessibility\\n\\nitem=accessibility\\ntitle=Accessibility\\nstate=now\\nplace=Privacy\\nhow=Flip the switch.\\nwhy=Moves windows\\n'")

        let output = try await spot("access").items(timeout: 60)

        XCTAssertEqual(output.parts.first { $0.id == "accessibility-switch" }?.title, "Flip the switch.")
    }

    func testNotNowOnlyClosesTheAskSoTheWalkEndsWithTheClose() async throws {
        let log = root.appendingPathComponent("calls")
        let app = tools.appendingPathComponent("openspot-app")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: app)
        try fake("openspot", "case \"$1\" in access | route) echo \"$*\" >> '\(log.path)'; exit 0 ;; esac\nexec '\(app.path)' \"$@\"")

        _ = try await spot("access").answer("later", timeout: 60)

        XCTAssertEqual(try String(contentsOf: log, encoding: .utf8), "route close\n")
    }

    func testItsMainButtonSaysAllowAndItsTitleIsTheQuestion() async throws {
        try fake("openspot", "printf 'item=grant\\nspot=agenda\\ntitle=Agenda\\nask=Agenda would like to access your calendars\\nstep=calendars\\nallow=Allow\\n\\nitem=calendars\\ntitle=Calendars\\nstate=now\\nplace=Privacy\\nwhy=Reads\\n'")

        let output = try await spot("access").items(timeout: 60)

        XCTAssertEqual(output.parts.first { $0.id == "open" }?.title, "Allow")
        XCTAssertEqual(output.parts.first { $0.id == "later" }?.title, "Not Now")
        XCTAssertEqual(output.parts.first { $0.id == "title" }?.title, "Agenda would like to access your calendars")
    }

    func testItsMainButtonTakesTheWordsOfTheRecord() async throws {
        try fake("openspot", "printf 'item=grant\\nspot=shot\\ntitle=Shot\\nask=Shot would like to record your screen\\nstep=screen\\nallow=Quit & Reopen\\n\\nitem=screen\\ntitle=Screen Recording\\nstate=now\\nwhy=Takes shots\\n'")

        let output = try await spot("access").items(timeout: 60)

        XCTAssertEqual(output.parts.first { $0.id == "open" }?.title, "Quit & Reopen")
    }

    func testItListensOnlyForTheEventsItHandles() throws {
        XCTAssertEqual(try spot("access").triggers.events, ["openspot.sheet.open"])
    }
}
