import CoreGraphics
import ImageIO
import XCTest
@testable import OpenspotCore

final class ChopLayerTests: XCTestCase {
    private var folder: URL!
    private var files: URL!
    private let retired = Retired()

    private final class Retired: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []

        var names: [String] {
            lock.withLock { kept }
        }

        func take(_ file: URL) throws {
            lock.withLock { kept.append(file.lastPathComponent) }
            try FileManager.default.removeItem(at: file)
        }
    }

    override func setUpWithError() throws {
        let root = try temporaryFolder(named: "chop-layer-\(UUID().uuidString)")
        folder = root.appendingPathComponent("chop", isDirectory: true)
        files = root.appendingPathComponent("files", isDirectory: true)
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
    }

    private var chop: ChopFolder {
        ChopFolder(url: folder, retire: { [retired] in try retired.take($0) })
    }

    private func text(_ name: String, _ text: String = "<svg/>") throws -> URL {
        let file = files.appendingPathComponent(name)
        try text.write(to: file, atomically: true, encoding: .utf8)
        return file
    }

    private func picture(_ name: String, red: CGFloat, green: CGFloat, blue: CGFloat, type: String = "public.jpeg") throws -> URL {
        let context = try XCTUnwrap(CGContext(data: nil, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: red, green: green, blue: blue, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
        let file = files.appendingPathComponent(name)
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, type as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return file
    }

    private func names() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    private func reason(_ work: @autoclosure () throws -> Void) -> String? {
        do {
            try work()
            return nil
        } catch {
            return (error as? SpotError)?.reason ?? "\(error)"
        }
    }

    func testTheShapeTakesAnSVGFileAndTheEarlierOneIsRetired() throws {
        try chop.place(try text("star.SVG", "<svg>1</svg>"), as: .shape)
        try chop.place(try text("moon.svg", "<svg>2</svg>"), as: .shape)

        XCTAssertEqual(names(), ["shape.svg"])
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("shape.svg"), encoding: .utf8), "<svg>2</svg>")
        XCTAssertEqual(retired.names, ["shape.svg"])
        XCTAssertEqual(chop.read().file(of: .shape), folder.appendingPathComponent("shape.svg").path)
        XCTAssertEqual(reason(try chop.place(try picture("a.jpg", red: 1, green: 0, blue: 0), as: .shape)), "The shape takes an `.svg` file.")
    }

    func testTheBodyAndTheFinishTakeAPictureAndKeepItAsPNG() throws {
        try chop.place(try picture("gold.jpg", red: 1, green: 0.8, blue: 0), as: .body)
        try chop.place(try picture("mask.jpg", red: 1, green: 1, blue: 1), as: .finish)

        XCTAssertEqual(names(), ["body.png", "finish.png"])
        XCTAssertEqual(PictureFormat(bytes: try Data(contentsOf: folder.appendingPathComponent("body.png"))), .png)
        XCTAssertEqual(chop.read().file(of: .body), folder.appendingPathComponent("body.png").path)
        XCTAssertEqual(chop.read().file(of: .finish), folder.appendingPathComponent("finish.png").path)
        XCTAssertEqual(reason(try chop.place(try text("notes.txt", "words"), as: .body)), "The body takes a picture.")
        XCTAssertEqual(reason(try chop.place(try text("notes.svg"), as: .finish)), "The finish takes a picture.")
        XCTAssertEqual(names(), ["body.png", "finish.png"])
        XCTAssertEqual(retired.names, [])
    }

    func testTheReliefIsANormalMapAHeightMapOrAShapeAndOnlyOneStays() throws {
        try chop.place(try picture("blue.png", red: 0.5, green: 0.5, blue: 1, type: "public.png"), as: .relief)
        XCTAssertEqual(names(), ["normal.png"])
        XCTAssertTrue(chop.read().artIsNormal)

        try chop.place(try picture("grey.jpg", red: 0.4, green: 0.4, blue: 0.4), as: .relief)
        XCTAssertEqual(names(), ["relief.png"])

        try chop.place(try text("mark.svg"), as: .relief)
        XCTAssertEqual(names(), ["relief.svg"])
        XCTAssertTrue(chop.read().artIsShape)
        XCTAssertEqual(retired.names, ["normal.png", "relief.png"])
        XCTAssertEqual(reason(try chop.place(try text("notes.txt", "words"), as: .relief)), "The relief takes a picture or an `.svg` file.")
        XCTAssertEqual(names(), ["relief.svg"])
    }

    func testALargePictureIsKeptSmallAndASmallOneKeepsItsSize() throws {
        let large = files.appendingPathComponent("large.png")
        try TestPicture.png(width: 1400, height: 700).write(to: large)
        let small = files.appendingPathComponent("small.png")
        try TestPicture.png(width: 48, height: 48).write(to: small)

        try chop.place(large, as: .body)
        try chop.place(small, as: .finish)

        let body = try Data(contentsOf: folder.appendingPathComponent("body.png"))
        XCTAssertLessThanOrEqual(body.count, ChopLayer.limit)
        XCTAssertLessThanOrEqual(try XCTUnwrap(TestPicture.read(body).width), ChopLayer.side)
        XCTAssertEqual(TestPicture.read(try Data(contentsOf: folder.appendingPathComponent("finish.png"))).width, 48)
    }

    func testAnSVGFileOverTheLimitIsRefusedAndTheEarlierOneStays() throws {
        try chop.place(try text("star.svg"), as: .shape)
        let large = try text("large.svg", String(repeating: " ", count: ChopLayer.limit + 1))

        XCTAssertEqual(reason(try chop.place(large, as: .shape)), "The shape takes an `.svg` file of 125 KB or less.")
        XCTAssertEqual(reason(try chop.place(large, as: .relief)), "The relief takes an `.svg` file of 125 KB or less.")
        XCTAssertEqual(names(), ["shape.svg"])
        XCTAssertEqual(retired.names, [])
    }

    func testARemovedLayerIsRetiredAndALayerWithNoFileStaysAsItIs() throws {
        try chop.place(try text("mark.svg"), as: .relief)
        try chop.place(try picture("gold.jpg", red: 1, green: 0.8, blue: 0), as: .body)

        try chop.remove(.relief)
        try chop.remove(.finish)

        XCTAssertEqual(names(), ["body.png"])
        XCTAssertEqual(retired.names, ["relief.svg"])
        XCTAssertNil(chop.read().file(of: .relief))
    }

    func testAChangeOfALayerMakesAChopThatCameWithASpotYourOwn() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "{}".write(to: folder.appendingPathComponent(ChopFiles.fileName), atomically: true, encoding: .utf8)
        try chop.place(try text("star.svg"), as: .shape)
        XCTAssertFalse(ChopFiles.isTravelled(folder))

        try "{}".write(to: folder.appendingPathComponent(ChopFiles.fileName), atomically: true, encoding: .utf8)
        try chop.remove(.shape)
        XCTAssertFalse(ChopFiles.isTravelled(folder))
    }

    func testEachLayerSaysWhatItShowsWithNoFile() {
        XCTAssertEqual(ChopLayer.allCases.map(\.title), ["Shape", "Body", "Relief", "Finish"])
        XCTAssertEqual(ChopLayer.shape.line(of: .plain), "A scalloped circle. Takes an .svg file.")
        XCTAssertEqual(ChopLayer.body.line(of: .plain), "The foil of your key. Takes a picture.")
        XCTAssertEqual(ChopLayer.relief.line(of: .plain), "A symbol. Takes a picture or an .svg file.")
        XCTAssertEqual(ChopLayer.finish.line(of: .plain), "Shows everywhere. Takes a picture, white where it shows.")
        XCTAssertEqual(ChopLayer.body.line(of: Chop(values: ["body": ["/chop/body.png"]])), "body.png")
    }
}
