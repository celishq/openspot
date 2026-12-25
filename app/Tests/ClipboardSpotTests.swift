import XCTest
@testable import OpenspotCore

final class ClipboardSpotTests: BuiltInCase {
    private var spot: Spot {
        get throws {
            let place = SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots)
            return try XCTUnwrap(try place.scan().scripts.first { $0.id == "clipboard" })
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
          "clipboard read") cat '\(root.appendingPathComponent("copied").path)'; exit 0 ;;
          "timeline add") { cat; echo; } >> '\(root.appendingPathComponent("added").path)'; echo e1; exit 0 ;;
          "screen shot") echo "$*" >> '\(log.path)'; printf 'PNG'; exit 0 ;;
          "timeline picture") printf 'timeline picture %s %s|%s\n' "$3" "$4" "$(cat)" >> '\(log.path)'; exit 0 ;;
          "clipboard copy") shift 2; printf 'clipboard copy %s|%s\\n' "$*" "$(cat)" >> '\(log.path)'; exit 0 ;;
          "timeline get") if [ "$3" = two ]; then printf '/a b.png\\n/c.png'; else printf 'whole of %s' "$3"; fi; exit 0 ;;
          "setting get") echo "$*" >> '\(log.path)'; echo false; exit 0 ;;
          "clipboard paste" | "notify "* | "spot open" | "attachment add") echo "$*" >> '\(log.path)'; exit 0 ;;
        esac
        exec '\(real.path)' "$@"
        """)
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
    }

    @discardableResult
    private func add(_ value: String, at: Date = Date()) throws -> String {
        try XCTUnwrap(try runs.timeline.add(Timeline.Draft(kind: .text, values: [value]), of: "clipboard", at: at)).id
    }

    func testTheNineNewestCopiesListFlatWithTheCopyBeforeTheLastSelectedThePeekOpenAndTheTimelineLast() async throws {
        let now = Date()
        for day in 0..<10 { try add("old \(day)", at: now.addingTimeInterval(-Double(10 + day) * 86_400)) }
        try add("before", at: now.addingTimeInterval(-60))
        try add("last", at: now)

        let frame = try await spot.items(timeout: 60)

        XCTAssertEqual(frame.items.prefix(3).map(\.title), ["last", "before", "old 0"])
        XCTAssertEqual(frame.items.filter(\.startsSelected).map(\.title), ["before"])
        XCTAssertEqual(Set(frame.items.map(\.section)), [nil])
        XCTAssertEqual(frame.items.count, 10)
        XCTAssertNil(frame.items.dropLast().last { $0.title == "old 7" })
        XCTAssertEqual(frame.items.last?.title, "Older in Timeline")
        XCTAssertTrue(frame.opensPeek)
        XCTAssertTrue(frame.hotkeys)
        XCTAssertTrue(try spot.isFound)
    }

    func testClipboardOffersNoPinAndNoNextPage() throws {
        XCTAssertNil(try spot.actions.first { $0.id == "pin" || $0.id == "unpin" })
        XCTAssertFalse(try spot.triggers.events.contains("openspot.sheet.more"))
    }

    func testAnEmptyHistorySaysToCopyWithNoSettingOfAnotherSpotRead() async throws {
        let empty = try await spot.items(timeout: 60)

        XCTAssertEqual(empty.items.map(\.title), ["Copy something, and it shows here."])
        XCTAssertEqual(effects, [])
    }

    func testItShipsOffAndReadsTheClipboardItself() throws {
        let spot = try self.spot

        XCTAssertTrue(spot.shipsOff)
        XCTAssertTrue(spot.uses.contains(.clipboardRead))
        XCTAssertTrue(spot.uses.contains(.attachment))
        XCTAssertFalse(spot.uses.contains(.spots))
    }

    private var added: [TextBlock] {
        TextBlock.blocks(in: (try? String(contentsOf: root.appendingPathComponent("added"), encoding: .utf8)) ?? "")
    }

    private func copy(_ blocks: String, keep: String = "30 days", pictures: String? = nil) async throws {
        try blocks.write(to: root.appendingPathComponent("copied"), atomically: true, encoding: .utf8)
        _ = try await spot.answer("openspot.clipboard.change", input: "setting.keep=\(keep)\n" + (pictures.map { "setting.pictures=\($0)\n" } ?? ""), timeout: 60)
    }

    func testKeepHistoryNeverKeepsNoCopy() async throws {
        try await copy("text=hi\napp=com.apple.Safari\n", keep: "Never")

        XCTAssertEqual(added.count, 0)
        XCTAssertEqual(effects, [])
    }

    func testAPanelOpenPutsWhatYouCopiedInTheLastTwoMinutesInTheField() async throws {
        _ = try await spot.answer(ScriptEntry.show.name, input: "input.openspot.event=openspot.panel.open\n", timeout: 60)

        XCTAssertEqual(effects, ["attachment add clipboard --within 2m"])
    }

    func testACopyNeverCapturesTheScreenAlsoWithAPictureChoiceKeptFromBefore() async throws {
        try await copy("text=a\n")
        try await copy("text=b\n", pictures: "The window")
        try await copy("text=c\n", pictures: "The whole screen")

        XCTAssertEqual(effects, [])
        XCTAssertFalse(try spot.uses.contains(.screen))
    }

    func testACopyGoesToTheTimelineWithItsKeyAndKeepInTheValueAndItsPeekAfterIt() async throws {
        try await copy("text=#FF3B30\n\nbox=color\nrole=peek\n\ntext=hex\nparent=color\nvalue=#FF3B30\n", keep: "7 days")

        XCTAssertEqual(added.map(\.firstLine), ["text=#FF3B30", "box=color", "text=hex"])
        XCTAssertEqual(added.first?.value("key")?.count, 16)
        XCTAssertEqual(added.first?.value("keep"), "7d")
        XCTAssertNil(added.last?.value("key"))
    }

    func testTheSameValueCopiedInTwoAppsHasOneKeyAndAPasswordGoesNowhere() async throws {
        try await copy("text=hi\napp=com.apple.Safari\n")
        try await copy("text=hi\napp=ru.keepcoder.Telegram\n")
        try await copy("")

        XCTAssertEqual(added.map { $0.value("app") }, ["com.apple.Safari", "ru.keepcoder.Telegram"])
        XCTAssertEqual(Set(added.map { $0.value("key") }).count, 1)
    }

    func testALockedTimelineShowsOneRowWhoseReturnUnlocksIt() async throws {
        try add("hidden")
        runs.timeline.lock()

        let frame = try await spot.items(timeout: 60)

        XCTAssertEqual(frame.items.map(\.title), ["Your Timeline is locked."])
        XCTAssertEqual(frame.items.first?.openTitle, "Unlock")
    }

    func testReturnCopiesTheWholeValueAndCommandReturnPastesIt() async throws {
        try await spot.perform("press", input: "input.openspot.item=a\n", timeout: 60)
        try await spot.perform("paste", input: "input.openspot.item=b\n", timeout: 60)
        try await spot.perform("press", input: "input.openspot.item=older\n", timeout: 60)

        XCTAssertEqual(effects, ["clipboard copy |whole of a", "notify Copied.", "clipboard paste --text whole of b"])
    }

    func testReturnCopiesEachFileOfACopyAndCommandReturnPastesThem() async throws {
        let input = "input.openspot.item=two\ninput.openspot.item.data.file=/a b.png\n"
        try await spot.perform("press", input: input, timeout: 60)
        try await spot.perform("paste", input: input, timeout: 60)

        XCTAssertEqual(effects, ["clipboard copy /a b.png /c.png|", "notify Copied.", "clipboard paste /a b.png /c.png"])
    }

    func testSearchListsTheBestThreeCopiesOnlyWithShowInSearchOn() async throws {
        for word in ["tea one", "tea two", "tea three", "tea four", "coffee"] { try add(word) }

        let off = try await spot.answer("search", input: "input.openspot.query=tea\n", timeout: 60)
        let on = try await spot.answer("search", input: "input.openspot.query=tea\nsetting.in-search=true\n", timeout: 60)

        XCTAssertTrue(off.items.isEmpty)
        XCTAssertEqual(on.items.count, 3)
        XCTAssertTrue(on.items.allSatisfy { $0.title.hasPrefix("tea") && $0.subtitle?.hasPrefix("Clipboard · ") == true })
    }

    func testItNeedsOnlyAccessibilityToPaste() throws {
        let spot = try XCTUnwrap(try SpotsFolder(url: temporaryFolder().appendingPathComponent("none"), core: repoSpots).scan().spots.first { $0.id == "clipboard" })

        let standing = SpotStanding(spot, statuses: [:], last: [:], refused: [:])

        XCTAssertEqual(standing.accesses, [.accessibility])
    }
}
