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

    func testAFileAndALinkGetTheirActionsButACopiedPictureGetsNoShowInFinder() throws {
        let things = try spot("things")
        let names = { (value: Subject) in things.thingActions.filter { $0.fits(value) }.map(\.name) }
        let copied = Subject(.files(FileKinds(["/a/shot.png"])), title: "Copied image", rest: .clipboard(ClipboardCopy(count: 1, image: URL(fileURLWithPath: "/a/shot.png"))))

        XCTAssertEqual(names(Subject(files: FileKinds(["/a/Invoice.pdf"]))), ["reveal", "path", "open", "paste"])
        XCTAssertEqual(names(Subject(url: "https://example.com")), ["link", "url"])
        XCTAssertEqual(names(Subject(text: "#ff8800")), ["copy"])
        XCTAssertEqual(names(copied), ["open", "paste"])
        XCTAssertEqual(things.thingActions.map { $0.key?.label ?? "" }, ["⌘R", "⇧⌘C", "⌘O", "⌘⏎", "⌘O", "⇧⌘C", ""])
    }

    func testThingsLeadsTheActionsOfAFileALinkAndATextInItsOwnOrder() throws {
        let things = try spot("things")

        XCTAssertEqual(things.thingActions.map(\.name), ["reveal", "path", "open", "paste", "link", "url", "copy"])
        XCTAssertEqual(things.thingActions.map { $0.leads ?? 0 }, [1, 2, 3, 4, 1, 2, 1])
    }
}
