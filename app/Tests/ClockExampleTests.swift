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
        let process = ScriptProcess(url: clock.url, mode: .stays, limit: 60, stopPause: 0.2, variables: ["PATH": "\(folder.path):/usr/bin:/bin"])
        defer { process.end() }
        var frames = process.start().makeAsyncIterator()

        process.send(Message(ScriptEntry.show.name), id: 1)
        var answer: String?
        var tick: String?
        var hasEnded = false
        while answer == nil || tick == nil, let frame = try await frames.next() {
            let output = Frame(text: frame)
            if output.ends == ["1"] { hasEnded = true }
            guard output.isPicture else { continue }
            if hasEnded { tick = frame } else { answer = frame }
        }

        XCTAssertTrue(clock.offers(.menuBar))
        XCTAssertEqual(answer, "frame=\nclass=gap-inner\n\ntext=time\nclass=menubar:flex\nvalue=22:15\n\ntext=time-detail\nclass=font-detail text-secondary\nvalue=Tokyo\n\n")
        XCTAssertEqual(tick, "frame=\nclass=gap-inner\n\ntext=time\nclass=menubar:flex\nvalue=22:15\n\ntext=time-detail\nclass=font-detail text-secondary\nvalue=Tokyo\n")
    }
}
