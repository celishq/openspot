import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import OpenspotCore

final class PictureKindTests: XCTestCase {
    func testAFullPictureIsAPictureAlsoInAFileWithAlpha() throws {
        XCTAssertEqual(PictureLibrary.readKind(of: try picture(filling: 1)), .pictures)
    }

    func testAPictureWithClearRoomAroundItIsASticker() throws {
        XCTAssertEqual(PictureLibrary.readKind(of: try picture(filling: 0.5)), .stickers)
    }

    func testAMovingPictureIsASticker() throws {
        XCTAssertEqual(PictureLibrary.readKind(of: try picture(filling: 1, frames: 2, as: .gif)), .stickers)
    }

    func testAFileThatIsNoPictureHasNoKind() throws {
        let file = try temporaryFolder().appendingPathComponent("words.png")
        try "words".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertNil(PictureLibrary.readKind(of: file))
    }

    private func picture(filling share: CGFloat, frames: Int = 1, as type: UTType = .png) throws -> URL {
        let side = 80
        let context = try XCTUnwrap(CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: CGFloat(side) * share, height: CGFloat(side)))
        let file = try temporaryFolder().appendingPathComponent("picture.\(type.preferredFilenameExtension ?? "png")")
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, type.identifier as CFString, frames, nil))
        let image = try XCTUnwrap(context.makeImage())
        for _ in 0..<frames { CGImageDestinationAddImage(destination, image, nil) }
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return file
    }
}
