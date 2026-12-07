import XCTest
@testable import OpenspotCore

final class ClipboardHistorySpotTests: BuiltInCase {
    private var history: Spot {
        get throws {
            let place = SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots)
            return try XCTUnwrap(try place.scan().scripts.first { $0.id == "clipboard-history" })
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
          "timeline get") printf 'whole of %s' "$3"; exit 0 ;;
          "setting get") echo "$*" >> '\(log.path)'; echo false; exit 0 ;;
          "clipboard paste" | "notify "* | "spot open") echo "$*" >> '\(log.path)'; exit 0 ;;
        esac
        exec '\(real.path)' "$@"
        """)
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
    }

    @discardableResult
    private func add(_ value: String, at: Date = Date()) throws -> String {
        try XCTUnwrap(try runs.timeline.add(Timeline.Draft(kind: .text, values: [value]), of: "clipboard", at: at)).id
    }

    func testTheCopiesListFlatNewestFirstWithTheCopyBeforeTheLastSelectedThePeekOpenAndTheTimelineLast() async throws {
        let now = Date()
        for day in 0..<10 { try add("old \(day)", at: now.addingTimeInterval(-Double(10 + day) * 86_400)) }
        try add("before", at: now.addingTimeInterval(-60))
        try add("last", at: now)

        let frame = try await history.items(timeout: 60)

        XCTAssertEqual(frame.items.prefix(3).map(\.title), ["last", "before", "old 0"])
        XCTAssertEqual(frame.items.filter(\.startsSelected).map(\.title), ["before"])
        XCTAssertEqual(frame.items.prefix(2).map(\.section), ["Today", "Today"])
        XCTAssertEqual(frame.items.count, 13)
        XCTAssertEqual(frame.items.last?.title, "Older in Timeline")
        XCTAssertTrue(frame.opensPeek)
        XCTAssertTrue(frame.hotkeys)
        XCTAssertTrue(try history.isFound)
    }

    func testItAsksOnlyForAccessibilityToPaste() throws {
        let spot = try history

        XCTAssertEqual(spot.needs.map(\.access), [.accessibility])
    }

    func testAPinnedCopyListsOnTop() async throws {
        let pinned = try add("keep me", at: Date().addingTimeInterval(-3_600))
        _ = runs.timeline.tag(pinned, "pinned", isOn: true)
        try add("last")

        let frame = try await history.items(timeout: 60)

        XCTAssertEqual(frame.items.map(\.title), ["keep me", "last", "Older in Timeline"])
        XCTAssertEqual(frame.items.first?.section, "Pinned")
    }

    func testAnEmptyHistorySaysToCopyAndWhereToKeepHistoryWithNoSettingOfAnotherSpotRead() async throws {
        let empty = try await history.items(timeout: 60)

        XCTAssertEqual(empty.items.map(\.title), ["Copy something, and it shows here."])
        XCTAssertEqual(empty.items.first?.subtitle, "Keep history must be on in the Settings of Clipboard.")
        XCTAssertEqual(empty.items.first?.openTitle, "Open Settings")
        XCTAssertEqual(effects, [])
    }

    func testReturnCopiesTheWholeValueAndCommandReturnPastesIt() async throws {
        try await history.perform("press", input: "input.openspot.item=a\n", timeout: 60)
        try await history.perform("paste", input: "input.openspot.item=b\n", timeout: 60)
        try await history.perform("press", input: "input.openspot.item=older\n", timeout: 60)

        XCTAssertEqual(effects, ["clipboard copy |whole of a", "notify Copied.", "clipboard paste --text whole of b"])
    }

    func testSearchListsTheBestThreeCopiesOnlyWithShowInSearchOn() async throws {
        for word in ["tea one", "tea two", "tea three", "tea four", "coffee"] { try add(word) }

        let off = try await history.answer("search", input: "input.openspot.query=tea\n", timeout: 60)
        let on = try await history.answer("search", input: "input.openspot.query=tea\nsetting.in-search=true\n", timeout: 60)

        XCTAssertTrue(off.items.isEmpty)
        XCTAssertEqual(on.items.count, 3)
        XCTAssertTrue(on.items.allSatisfy { $0.title.hasPrefix("tea") && $0.subtitle?.hasPrefix("Clipboard History · ") == true })
    }
}
