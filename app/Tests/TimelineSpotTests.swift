import XCTest
@testable import OpenspotCore

final class TimelineSpotTests: BuiltInCase {
    private var window: Spot {
        get throws {
            try spot("timeline")
        }
    }

    private var log: URL {
        root.appendingPathComponent("effects")
    }

    private var effects: [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    override func setUp() async throws {
        try await super.setUp()
        let real = tools.appendingPathComponent("openspot-app")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", """
        case "$1 $2" in
          "clipboard copy") printf 'clipboard copy %s|%s\\n' "$3" "$(cat)" >> '\(log.path)'; exit 0 ;;
          "timeline get") echo "$*" >> '\(log.path)'; printf 'whole of %s' "$3"; exit 0 ;;
          "clipboard paste" | "notify "* | "spot open" | "timeline open") echo "$*" >> '\(log.path)'; exit 0 ;;
        esac
        exec '\(real.path)' "$@"
        """)
        try fake("open", "echo \"open $*\" >> '\(log.path)'")
        try FileManager.default.createSymbolicLink(at: core.appendingPathComponent("openspot.spot"), withDestinationURL: repoSpots.appendingPathComponent("openspot.spot"))
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
    }

    func testOpenTimelineOpensTheWindowAndHasNoKeepForOfItsOwn() async throws {
        try await window.perform("open", timeout: 60)

        XCTAssertNil(try window.settings.first { $0.id == "keep" })
        XCTAssertEqual(effects, ["timeline open"])
    }

    func testPauseKeepsNothingForAnHour() async throws {
        try await window.perform("pause", timeout: 60)

        let added = try runs.timeline.add(Timeline.Draft(kind: .text, values: ["hidden"]), of: "clipboard-history", at: Date())
        XCTAssertNil(added)

        try await window.perform("resume", timeout: 60)
        XCTAssertNotNil(try runs.timeline.add(Timeline.Draft(kind: .text, values: ["kept"]), of: "clipboard-history", at: Date()))
    }

    func testDeleteTheLastFifteenMinutesWaitsBehindItsToastAndDeletesOnlyThem() async throws {
        let old = try XCTUnwrap(try runs.timeline.add(Timeline.Draft(kind: .text, values: ["old"]), of: "clipboard-history", at: Date().addingTimeInterval(-3_600)))
        _ = try runs.timeline.add(Timeline.Draft(kind: .text, values: ["new"]), of: "clipboard-history", at: Date())

        try await window.perform("delete-recent", timeout: 60)

        XCTAssertEqual(runs.timeline.list(Timeline.Query(), at: Date())?.map(\.id), [old.id])
        XCTAssertEqual(effects, ["notify Deleted 1 entry."])
        XCTAssertEqual(try window.actions.first { $0.id == "delete-recent" }?.confirm, "Deleting the last 15 minutes.")
    }

    func testTheCommandOpensTheWindowAndTheTimelineHasNoSheet() async throws {
        try await window.perform("command", input: "input.name=timeline\n", timeout: 60)

        XCTAssertEqual(effects, ["timeline open"])
        XCTAssertFalse(try window.hasSheet)
        XCTAssertEqual(try window.mainCommand, "open")
    }

    func testSearchTimelineIsGoneSoTheWindowIsTheOneTimeline() throws {
        let spots = try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan().scripts.map(\.id)

        XCTAssertTrue(spots.contains("openspot/timeline"))
        XCTAssertFalse(spots.contains("openspot/timeline-search"))
    }
}
