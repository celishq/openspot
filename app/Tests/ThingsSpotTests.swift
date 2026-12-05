import XCTest
@testable import OpenspotCore

final class ThingsSpotTests: BuiltInCase {
    func testAFileShowsInFinderOpensAndGivesItsPath() async throws {
        let things = try spot("things")
        let file = root.appendingPathComponent("Invoice.pdf")
        try "pdf".write(to: file, atomically: true, encoding: .utf8)

        try await things.perform("reveal", input: "input.file=\(file.path)\n", timeout: 60)
        try await things.perform("open", input: "input.file=\(file.path)\n", timeout: 60)
        try await things.perform("path", input: "input.file=\(file.path)\n", timeout: 60)

        XCTAssertEqual(mac.files, ["reveal \(file.path)", "open \(file.path)"])
        XCTAssertEqual(clipboard.text(), file.path)
    }

    func testALinkAndATextAreCopied() async throws {
        let things = try spot("things")

        try await things.perform("url", input: "input.url=https://example.com/a\n", timeout: 60)
        let link = clipboard.text()
        try await things.perform("copy", input: "input.text=#ff8800\n", timeout: 60)

        XCTAssertEqual([link, clipboard.text()], ["https://example.com/a", "#ff8800"])
    }

    func testATextALinkAndAFilePasteAndLeaveTheClipboardAsItWas() async throws {
        let things = try spot("things")
        let file = root.appendingPathComponent("shot.png")
        try "png".write(to: file, atomically: true, encoding: .utf8)
        clipboard.copy("kept")

        try await things.perform("paste-text", input: "input.text=hello\n", timeout: 60)
        try await things.perform("paste-link", input: "input.url=https://example.com/a\n", timeout: 60)
        try await things.perform("paste", input: "input.file=\(file.path)\n", timeout: 60)

        XCTAssertEqual(clipboard.lent, ["hello", "https://example.com/a", file.absoluteString])
        XCTAssertEqual(clipboard.text(), "kept")
    }

    func testAFileALinkAndACopiedPictureGetTheirActions() throws {
        let things = try spot("things")
        let names = { (value: Thing) in things.thingActions.filter { $0.fits(value) }.map(\.name) }
        let copied = Thing(.files(FileKinds(["/a/shot.png"])), title: "Copied image", rest: .clipboard(ClipboardCopy(count: 1, image: URL(fileURLWithPath: "/a/shot.png"))))

        XCTAssertEqual(names(Thing(files: FileKinds(["/a/Invoice.pdf"]))), ["file", "reveal", "path", "open", "paste"])
        XCTAssertEqual(names(Thing(url: "https://example.com")), ["link", "url", "paste-link"])
        XCTAssertEqual(names(Thing(text: "#ff8800")), ["copy", "paste-text"])
        XCTAssertEqual(names(copied), ["file", "reveal", "path", "open", "paste"])
        XCTAssertEqual(things.thingActions.map { $0.key?.label ?? "" }, ["⌘C", "⌘R", "⇧⌘C", "⌘O", "⌘⏎", "⌘O", "⇧⌘C", "⌘C", "⌘⏎", "⌘⏎"])
    }

    func testThingsIsNotFoundInSearchNorArrangedButKeepsItsActions() throws {
        let things = try spot("things")

        XCTAssertEqual([things.isFound, things.isOnPanel, things.places.contains(.panel)], [false, false, false])
        XCTAssertEqual(things.thingActions.count, 10)
    }

    func testEachActionOfTheShippedOrderIsAnActionOfAShippedSpot() throws {
        let defaults = Config(text: try String(contentsOf: Repo.root.appendingPathComponent("app/defaults.toml"), encoding: .utf8))
        let spots = try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan().scripts
        let actions = Set(spots.flatMap { spot in spot.thingActions.map { ActionOrder.id(of: $0.name, in: spot.id) } })

        let named = defaults.actionOrder.lists.values.flatMap { $0 }.filter { $0 != "*" }

        XCTAssertEqual(defaults.faults, [])
        XCTAssertFalse(named.isEmpty)
        XCTAssertEqual(named.filter { !actions.contains($0) }, [])
    }

    func testReturnCopiesEachValueByTheShippedOrder() throws {
        let defaults = Config(text: try String(contentsOf: Repo.root.appendingPathComponent("app/defaults.toml"), encoding: .utf8))
        let titles = Dictionary(uniqueKeysWithValues: try spot("things").thingActions.map { (ActionOrder.id(of: $0.name, in: "openspot/things"), $0.title) })

        let firsts = defaults.actionOrder.lists.values.compactMap { $0.first.flatMap { titles[$0] } }

        XCTAssertEqual(firsts.count, defaults.actionOrder.lists.count)
        XCTAssertEqual(firsts.filter { !$0.hasPrefix("Copy") }, [])
    }
}
