import XCTest
@testable import OpenspotCore

final class AccessSpotTests: BuiltInCase {
    func testNotNowOnlyClosesTheAskSoTheWalkEndsWithTheClose() async throws {
        let log = root.appendingPathComponent("calls")
        let app = tools.appendingPathComponent("openspot-app")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: app)
        try fake("openspot", "case \"$1\" in access | route) echo \"$*\" >> '\(log.path)'; exit 0 ;; esac\nexec '\(app.path)' \"$@\"")

        _ = try await spot("access").answer("later", timeout: 60)

        XCTAssertEqual(try String(contentsOf: log, encoding: .utf8), "route close\n")
    }

    func testItListensOnlyForTheEventsItHandles() throws {
        XCTAssertEqual(try spot("access").triggers.events, ["sheet.open"])
    }
}
