import ImageIO
import XCTest
@testable import OpenspotCore

final class ThingHeadTests: XCTestCase {
    private func node(_ id: String, of details: ThingHead?) -> ViewNode? {
        details?.tree.node(id)
    }

    func testALinkShowsItsTitleOverItsHostAndFilesTheirCountAndFolder() {
        let link = ThingHead(Subject(url: "https://developer.apple.com/documentation/swiftui", title: "SwiftUI"))
        let files = ThingHead(Subject(files: FileKinds(["/a/docs/one.md", "/a/docs/two.md"])))

        XCTAssertEqual([node("words", of: link)?.title, node("caption", of: link)?.title], ["SwiftUI", "developer.apple.com"])
        XCTAssertEqual([node("words", of: files)?.title, node("caption", of: files)?.title], ["2 files", "docs"])
    }

    func testAFileShowsItselfAsAPictureAndAudioAWaveform() {
        func picture(_ path: String) -> Icon? {
            node("picture", of: ThingHead(Subject(files: FileKinds([path]))))?.icon
        }

        XCTAssertEqual(picture("/a/shot.PNG"), .image("/a/shot.PNG"))
        XCTAssertEqual(picture("/a/talk.mov"), .image("/a/talk.mov"))
        XCTAssertEqual(picture("/a/notes.md"), .file("/a/notes.md"))
        XCTAssertEqual(picture("/a/song.mp3"), .symbol("waveform"))
        XCTAssertNil(node("picture", of: ThingHead(Subject(text: "words"))))
    }

    func testAClassWithTheDetailsPrefixAppliesInTheDetailsAndOneForStripCardsDoesNot() throws {
        let blocks = TextBlock.blocks(in: "frame=\nclass=flex-col\n\ntext=a\ntitle=A\nclass=details:hidden\n\ntext=b\ntitle=B\nclass=strip:hidden\n")
        let details = ThingHead(Subject(.url("https://example.com"), details: blocks))

        XCTAssertEqual(details.tree.node("a")?.style.resolved(for: ThingHead.variants).isHidden, true)
        XCTAssertNotEqual(details.tree.node("b")?.style.resolved(for: ThingHead.variants).isHidden, true)
    }

    func testACopiedImageShowsASmallThumbnailSavedOnceFromItsBytes() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let board = FakeClipboard()
        board.copy(image: try Self.png(width: 1200, height: 600), kind: "png")
        let value = try XCTUnwrap(Clipboard(board: board).value(count: board.count(), images: folder))

        guard case .image(let path)? = node("picture", of: ThingHead(value))?.icon else { return XCTFail("no thumbnail") }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(max(image.width, image.height), Clipboard.thumbnailPixels)
        XCTAssertLessThan(data.count, 200_000)
    }

    private static func png(width: Int, height: Int) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0.5, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
