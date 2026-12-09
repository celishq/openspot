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
        let process = try ServedSpot(url: clock.url, name: clock.url.path, folder: folder, variables: ["PATH": "\(folder.path):/usr/bin:/bin"], base: ProcessInfo.processInfo.environment)
        defer { process.stop() }
        var frames = process.start().makeAsyncIterator()

        process.send(text: Message(ScriptEntry.show.name).block(id: 1))
        var answer: String?
        var tick: String?
        var hasEnded = false
        while answer == nil || tick == nil, let frame = try await frames.next() {
            let output = Frame(text: frame)
            if output.marks.ends == ["1"] { hasEnded = true }
            guard output.isPicture else { continue }
            if hasEnded { tick = frame } else { answer = frame }
        }

        XCTAssertTrue(clock.offers(.menuBar))
        for (name, frame) in [("the answer", answer), ("the tick", tick)] {
            let tree = Frame(text: frame ?? "").tree
            XCTAssertEqual(tree.node("time")?.block.value("value"), "22:15", name)
            XCTAssertEqual(tree.node("time-detail")?.block.value("value"), "Tokyo", name)
        }
    }
}
