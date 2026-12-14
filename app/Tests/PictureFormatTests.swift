import ImageIO
import XCTest
@testable import OpenspotCore

final class PictureFormatTests: XCTestCase {
    private func tiff(of sizes: [Int]) throws -> Data {
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.tiff" as CFString, sizes.count, nil))
        for size in sizes {
            let source = try XCTUnwrap(CGImageSourceCreateWithData(try TestPicture.png(width: size, height: size) as CFData, nil))
            CGImageDestinationAddImage(destination, try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil)), nil)
        }
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    func testAPngOfAPictureTakesItsLargestFrameNoWiderThanTheSide() throws {
        let png = try XCTUnwrap(PictureFormat.png(of: try tiff(of: [16, 300]), side: 256))

        XCTAssertEqual(TestPicture.read(png).type, "public.png")
        XCTAssertEqual(TestPicture.read(png).width, 256)
    }

    func testAPngKeepsASmallPictureAtItsSizeAndTakesNothingThatIsNoPicture() throws {
        let png = try XCTUnwrap(PictureFormat.png(of: try TestPicture.png(width: 48, height: 48), side: 256))

        XCTAssertEqual(TestPicture.read(png).width, 48)
        XCTAssertNil(PictureFormat.png(of: Data("<html>".utf8), side: 256))
    }
}
