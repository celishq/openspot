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

        XCTAssertEqual([node("words", of: link)?.value, node("caption", of: link)?.value], ["SwiftUI", "developer.apple.com"])
        XCTAssertEqual([node("words", of: files)?.value, node("caption", of: files)?.value], ["2 files", "docs"])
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
        XCTAssertEqual(node("words", of: shot)?.value, "shot.PNG")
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
        let blocks = TextBlock.blocks(in: "frame=\nclass=flex-col\n\ntext=a\nvalue=A\nclass=attachments:hidden\n\ntext=b\nvalue=B\nclass=strip:hidden\n")
        let details = ThingHead(Thing(.url("https://example.com"), details: blocks))

        XCTAssertEqual(details.tree.node("a")?.style.resolved(for: ThingHead.variants).isHidden, true)
        XCTAssertNotEqual(details.tree.node("b")?.style.resolved(for: ThingHead.variants).isHidden, true)
    }

    func testACopiedImageSpansTheHeadWithAThumbnailSharpAtTheHeadsWidth() throws {
        let folder = try temporaryFolder().appendingPathComponent("images")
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

    func testEveryHeadOfTheMenuKeepsOneHeight() throws {
        let chip = try XCTUnwrap(ThingHead(AttachmentChip(source: "tab", app: nil, look: .symbol("link"), state: .loading)))
        let heads = [Thing(url: "https://example.com/a", title: "A"), Thing(text: String(repeating: "word ", count: 80)), Thing(files: FileKinds(["/a/Invoice.pdf"]))].map { ThingHead($0) } + [chip]

        XCTAssertEqual(Set(heads.map(\.room)), [SpotTokens.menuHeadRoom])
    }

    func testALinkOrATextTakesTwoLinesForItsTitleAndAFileOne() {
        let classes = { (value: Thing) in ThingHead(value).blocks.first { $0.firstLine == "text=words" }?.value("class") ?? "" }

        XCTAssertTrue(classes(Thing(url: "https://example.com/a", title: "A")).contains("line-clamp-2"))
        XCTAssertTrue(classes(Thing(text: "Dear Ann")).contains("line-clamp-2"))
        XCTAssertTrue(classes(Thing(files: FileKinds(["/a/Invoice.pdf"]))).contains("truncate"))
    }

    func testTheHeadPutsItsWordsFirstAndItsIconOrPictureAfterThem() throws {
        let failed = try XCTUnwrap(ThingHead(AttachmentChip(source: "tab", app: nil, look: .symbol("link"), state: .failed(Failure("Openspot can't read Safari.")))))
        let file = ThingHead(Thing(files: FileKinds(["/a/Invoice.pdf"])))

        XCTAssertEqual(failed.blocks.map(\.firstLine).dropFirst(), ["box=lines", "text=words", "picture=symbol"])
        XCTAssertEqual(file.blocks.map(\.firstLine).dropFirst(), ["box=lines", "text=words", "text=caption", "picture=picture"])
    }

    func testAFileReadFromDiskShowsItsSizeAndItsDayInTheFacts() throws {
        let folder = try temporaryFolder()
        let file = folder.appendingPathComponent("Invoice.pdf")
        try Data(count: 2_400_000).write(to: file)
        let day = Date(timeIntervalSinceNow: -86_400)
        try FileManager.default.setAttributes([.modificationDate: day], ofItemAtPath: file.path)

        let facts = ThingFacts(Thing(files: FileKinds.Disk().read([file.path])))

        XCTAssertEqual(facts.caption, "\(folder.lastPathComponent) · \(Int64(2_400_000).formatted(.byteCount(style: .file))) · Yesterday")
        XCTAssertNil(ThingFacts.day(day.addingTimeInterval(86_400)))
    }

    func testTheHeadSaysWhatTheThingIsInANameAndALineOfFacts() {
        let long = "Invoice for the services of November 2026 final version two.pdf"
        let file = ThingFacts(Thing(files: FileKinds(["/Users/a/Downloads/\(long)"])))
        let link = ThingFacts(Thing(url: "https://github.com/o/r/pull/12", title: "Fix the menu"))
        let text = ThingFacts(Thing(text: "Dear Ann,\nthank you"))
        let colour = ThingFacts(Thing(text: "#ff8800"))

        let picture = ThingFacts(Thing(files: FileKinds(["/Users/a/Desktop/\(long.replacingOccurrences(of: ".pdf", with: ".png"))"])))
        let bare = ThingFacts(Thing(files: FileKinds(["/Users/a/Downloads/Makefile"])))

        XCTAssertEqual(file.caption, "Downloads")
        XCTAssertEqual(bare.caption, "Downloads · File")
        XCTAssertTrue(file.title.hasSuffix("two.pdf") && file.title.contains("…"), file.title)
        XCTAssertEqual(file.title.count, SpotTokens.menuHeadCharacters)
        XCTAssertEqual(picture.title.count, SpotTokens.menuHeadWideCharacters)
        XCTAssertGreaterThan(SpotTokens.menuHeadWideCharacters, SpotTokens.menuHeadCharacters)
        XCTAssertEqual(file.picture, "/Users/a/Downloads/\(long)")
        XCTAssertEqual([link.title, link.caption], ["Fix the menu", "github.com"])
        XCTAssertNil(link.picture)
        XCTAssertEqual([text.title, text.caption], ["Dear Ann,", "4 words"])
        XCTAssertEqual([colour.title, colour.caption, colour.picture], ["#ff8800", "Colour", "#ff8800"])
    }
}
