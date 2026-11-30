import XCTest
@testable import OpenspotCore

@MainActor
final class ActionOrderTests: AttachmentCase {
    private func clips(_ more: String = "") throws {
        let actions = [("cut", "Cut"), ("trim", "Trim"), ("play", "Play")].map { "[actions.\($0.0)]\ntitle = '\($0.1)'\noffers = ['attachments']\ninputs.file = { type = 'file', required = true }\n\(more)" }
        try script("clips", toml: "title = 'Clips'\n" + actions.joined(separator: "\n"), "case \"$1\" in show|\"\") printf 'text=x\\ntitle=Clips\\n' ;; esac")
    }

    private func order(_ lines: String) throws {
        let config = folder.appendingPathComponent("config", isDirectory: true)
        try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
        try "[action-order]\n\(lines)\n".write(to: config.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
    }

    private func openMovie() async throws {
        let movie = path("a.mov")
        FileManager.default.createFile(atPath: movie, contents: Data())
        try source("finder", adds: "file='\(movie)'")
        host.frontApp = FrontApp(bundleID: "com.apple.finder")
        await open()
        try await wait("the value of the file") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
    }

    private var shown: [String] {
        model.visible.map(\.state.title)
    }

    func testTheOrderOfFilesPutsItsActionsFirstAlsoForAMovie() async throws {
        try clips()
        try order("file = [\"clips.play\", \"*\"]")

        try await openMovie()

        XCTAssertEqual(shown, ["Play", "Cut", "Trim"])
    }

    func testTheOrderOfTheExactTypeWinsOverTheOrderOfFiles() async throws {
        try clips()
        try order("file = [\"clips.play\", \"*\"]\nvideo = [\"clips.trim\", \"*\"]")

        try await openMovie()

        XCTAssertEqual(shown, ["Trim", "Cut", "Play"])
    }

    func testAnActionAfterTheStarComesAfterEveryOtherAction() async throws {
        try clips()
        try order("file = [\"*\", \"clips.cut\"]")

        try await openMovie()

        XCTAssertEqual(shown, ["Trim", "Play", "Cut"])
    }

    func testAnOrderOfAnUnknownTypeIsAFaultOfTheConfig() {
        let config = Config(text: "[action-order]\nmovie = [\"clips.cut\"]\n")

        XCTAssertEqual(config.faults, ["config.toml: action-order has movie, which is not a type. Use image, video, audio, text, link, color, file, folder, spot."])
    }

    func testAnActionThatTakesNoCopiesSkipsAThingThatOpenspotKeepsACopyOf() async throws {
        try clips("copies = false")
        await open()
        let spot = try XCTUnwrap(model.sheets["clips"]?.spot)
        let file = Subject(files: FileKinds(["/a/shot.png"]))
        let copied = Subject(.files(FileKinds(["/a/shot.png"])), title: "Copied image", rest: .clipboard(ClipboardCopy(count: 1, image: URL(fileURLWithPath: "/a/shot.png"))))

        XCTAssertTrue(spot.offers(file))
        XCTAssertFalse(spot.offers(copied))
    }
}
