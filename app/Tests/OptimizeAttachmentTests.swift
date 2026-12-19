import XCTest
@testable import OpenspotCore

@MainActor
final class OptimizeAttachmentTests: AttachmentCase {
    private let board = FakeClipboard()

    override var runEnvironment: [String: String] {
        super.runEnvironment.merging(["PATH": "\(client.deletingLastPathComponent().path):/usr/bin:/bin"]) { _, new in new }
    }

    override func setUp() async throws {
        try await super.setUp()
        listen(CommandAPI(mac: Mac(clipboard: board), places: model.files, app: ModelApp(model: model), runs: model.runs))
        _ = try await OptimizeSpot.build(into: spots)
    }

    func testTabOnACopiedPictureOffersOptimizeAndCopiesTheSmallerPicture() async throws {
        let picture = try TestPicture.png(width: 3000, height: 1500)
        board.copy(image: picture, kind: "png")
        try script("copy", toml: "title = 'copy'\nuses = { attachment = '', clipboard-read = '' }\n\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) \(cli) attachment add clipboard ;;
        esac
        """)
        await open()
        try await wait("the copied picture") { self.chips.first?.value != nil }
        let copies = board.count()

        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        XCTAssertEqual(actions.first, "Optimize")
        pressReturn()

        try await wait("the smaller picture") { self.board.count() == copies + 1 }
        let copied = board.picture()
        XCTAssertEqual(board.types(), [PictureFormat.jpeg.rawValue])
        XCTAssertLessThan(copied.count, picture.count)
        XCTAssertEqual(TestPicture.read(copied).width, 2048)
    }
}
