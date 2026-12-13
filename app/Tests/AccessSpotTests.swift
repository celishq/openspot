import XCTest
@testable import OpenspotCore

final class AccessSpotTests: BuiltInCase {
    func testItsLineUnderTheTitleIsTheMessageOfTheRecord() async throws {
        try fake("openspot", "printf 'item=grant\\nspot=windows\\ntitle=Windows\\nask=Moves windows\\nmessage=To do this, flip the switch.\\nstep=accessibility\\n\\nitem=accessibility\\ntitle=Accessibility\\nstate=now\\n'")

        let output = try await spot("access").items(timeout: 60)

        XCTAssertEqual(output.parts.first { $0.id == "message" }?.title, "To do this, flip the switch.")
    }

    func testNotNowOnlyClosesTheAskSoTheWalkEndsWithTheClose() async throws {
        let log = root.appendingPathComponent("calls")
        let app = tools.appendingPathComponent("openspot-app")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: app)
        try fake("openspot", "case \"$1\" in access | route) echo \"$*\" >> '\(log.path)'; exit 0 ;; esac\nexec '\(app.path)' \"$@\"")

        _ = try await spot("access").answer("later", timeout: 60)

        XCTAssertEqual(try String(contentsOf: log, encoding: .utf8), "route close\n")
    }

    func testItsMainButtonTakesTheWordsOfTheRecordAndItsTitleIsTheQuestion() async throws {
        let cases = [
            (record: "item=grant\\nspot=agenda\\ntitle=Agenda\\nask=Agenda would like to access your calendars\\nstep=calendars\\nallow=Allow\\n\\nitem=calendars\\ntitle=Calendars\\nstate=now\\nplace=Privacy\\nwhy=Reads\\n", allow: "Allow", ask: "Agenda would like to access your calendars"),
            (record: "item=grant\\nspot=shot\\ntitle=Shot\\nask=Shot would like to record your screen\\nstep=screen\\nallow=Quit & Reopen\\n\\nitem=screen\\ntitle=Screen Recording\\nstate=now\\nwhy=Takes shots\\n", allow: "Quit & Reopen", ask: "Shot would like to record your screen")
        ]
        for one in cases {
            try fake("openspot", "printf '\(one.record)'")

            let output = try await spot("access").items(timeout: 60)

            XCTAssertEqual(output.parts.first { $0.id == "open" }?.title, one.allow, one.allow)
            XCTAssertEqual(output.parts.first { $0.id == "later" }?.title, "Not Now", one.allow)
            XCTAssertEqual(output.parts.first { $0.id == "title" }?.title, one.ask, one.allow)
        }
    }
}
