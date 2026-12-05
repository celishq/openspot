import ImageIO
import XCTest
@testable import OpenspotCore

final class ThingHeadTests: XCTestCase {
    private func node(_ id: String, of details: ThingHead?) -> ViewNode? {
        details?.tree.node(id)
    }

    func testALinkShowsItsTitleOverItsHostAndFilesTheirCountAndFolder() {
        let link = ThingHead(Thing(url: "https://developer.apple.com/documentation/swiftui", title: "SwiftUI"))
        let files = ThingHead(Thing(files: FileKinds(["/a/docs/one.md", "/a/docs/two.md"])))

        XCTAssertEqual([node("words", of: link)?.title, node("caption", of: link)?.title], ["SwiftUI", "developer.apple.com"])
        XCTAssertEqual([node("words", of: files)?.title, node("caption", of: files)?.title], ["2 files", "docs"])
    }

    func testAFileShowsItselfAsAPictureAndAudioAWaveform() {
        func picture(_ path: String) -> Icon? {
            node("picture", of: ThingHead(Thing(files: FileKinds([path]))))?.icon
        }

        XCTAssertEqual(picture("/a/notes.md"), .file("/a/notes.md"))
        XCTAssertEqual(picture("/a/song.mp3"), .symbol("waveform"))
        XCTAssertNil(node("picture", of: ThingHead(Thing(text: "words"))))
    }

    func testAPictureSpansTheHeadOverItsTitleAndGrowsTheRoomByItsBand() {
        let shot = ThingHead(Thing(files: FileKinds(["/a/shot.PNG"])))
        let notes = ThingHead(Thing(files: FileKinds(["/a/notes.md"])))

        XCTAssertEqual(shot.band?.picture, "/a/shot.PNG")
        XCTAssertNil(node("picture", of: shot))
        XCTAssertEqual(node("words", of: shot)?.title, "shot.PNG")
        XCTAssertEqual(shot.room, notes.room + (shot.band?.height ?? 0) + SpotTokens.menuPadding)
        XCTAssertNil(notes.band)
    }

    func testAVideoSpansTheHeadLikeAPicture() {
        let talk = ThingHead(Thing(files: FileKinds(["/a/talk.mov"])))
        let notes = ThingHead(Thing(files: FileKinds(["/a/notes.md"])))

        XCTAssertEqual(talk.band?.picture, "/a/talk.mov")
        XCTAssertNil(node("picture", of: talk))
        XCTAssertEqual(talk.room, notes.room + (talk.band?.height ?? 0) + SpotTokens.menuPadding)
    }

    func testThePictureBandTakesThePicturesRatioUpToItsHighestShare() throws {
        let folder = try temporaryFolder()
        func band(width: Int, height: Int) throws -> CGFloat {
            let file = folder.appendingPathComponent("\(width)x\(height).png")
            try Self.png(width: width, height: height).write(to: file)
            return ThingHead(Thing(files: FileKinds.Disk().read([file.path]))).band?.height ?? 0
        }
        let width = SpotTokens.menuHeadBandSize.width

        XCTAssertEqual(try band(width: 1200, height: 600), (width / 2).rounded())
        XCTAssertEqual(try band(width: 600, height: 1200), (width * SpotTokens.menuHeadBandMaxShare).rounded())
        XCTAssertEqual(ThingHead(Thing(files: FileKinds(["/a/gone.png"]))).band?.height, SpotTokens.menuHeadBandSize.height)
    }

    func testACopiedImageBandTakesTheRatioOfItsThumbnail() throws {
        let board = FakeClipboard()
        board.copy(image: try Self.png(width: 1200, height: 400), kind: "png")
        let value = try XCTUnwrap(Clipboard(board: board).value(count: board.count(), images: try temporaryFolder()))

        XCTAssertEqual(ThingHead(value).band?.height, (SpotTokens.menuHeadBandSize.width / 3).rounded())
    }

    func testAClassWithTheDetailsPrefixAppliesInTheDetailsAndOneForStripCardsDoesNot() throws {
        let blocks = TextBlock.blocks(in: "frame=\nclass=flex-col\n\ntext=a\ntitle=A\nclass=attachments:hidden\n\ntext=b\ntitle=B\nclass=strip:hidden\n")
        let details = ThingHead(Thing(.url("https://example.com"), details: blocks))

        XCTAssertEqual(details.tree.node("a")?.style.resolved(for: ThingHead.variants).isHidden, true)
        XCTAssertNotEqual(details.tree.node("b")?.style.resolved(for: ThingHead.variants).isHidden, true)
    }

    func testACopiedImageSpansTheHeadWithAThumbnailSharpAtTheHeadsWidth() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let board = FakeClipboard()
        board.copy(image: try Self.png(width: 1200, height: 600), kind: "png")
        let value = try XCTUnwrap(Clipboard(board: board).value(count: board.count(), images: folder))

        let path = try XCTUnwrap(ThingHead(value).band?.picture)
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(max(image.width, image.height), Clipboard.thumbnailPixels)
        XCTAssertGreaterThanOrEqual(CGFloat(image.width), SpotTokens.menuHeadBandSize.width * SpotTokens.pictureScale)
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
