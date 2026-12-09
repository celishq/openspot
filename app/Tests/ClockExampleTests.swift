import XCTest
@testable import OpenspotCore

final class ClockExampleTests: RepoSpotsCase {
    func testItShowsTheTimeOfItsZoneAndPrintsItAgainAtTheNextMinute() async throws {
        let folder = try temporaryFolder()
        try """
        #!/bin/sh
        case "$1" in
          +%-S) echo 59 ;;
          *) [ "$TZ" = Asia/Tokyo ] && echo 22:15 || echo 13:15 ;;
        esac
        """.writeScript(to: folder.appendingPathComponent("date"))
        let clock = try spot(named: "World clock")
        let served = try ServedSpot(program: clock.url, name: clock.url.path, home: folder, tools: folder)
        defer { served.stop() }

        try await wait("the answer and the tick") { served.frames.ends == ["0"] && served.all.filter { Frame(text: $0).isPicture }.count >= 2 }
        let pictures = served.all.filter { Frame(text: $0).isPicture }
        let answer = pictures.first
        let tick = pictures.dropFirst().first

        XCTAssertTrue(clock.offers(.menuBar))
        for (name, frame) in [("the answer", answer), ("the tick", tick)] {
            let tree = Frame(text: frame ?? "").tree
            XCTAssertEqual(tree.node("time")?.block.value("value"), "22:15", name)
            XCTAssertEqual(tree.node("time-detail")?.block.value("value"), "Tokyo", name)
        }
    }
}
