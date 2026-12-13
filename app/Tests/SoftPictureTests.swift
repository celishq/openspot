import CoreGraphics
import XCTest


final class SoftPictureTests: XCTestCase {
    func testAGreyPictureSoftensIntoAPicture() throws {
        let grey = try XCTUnwrap(CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        grey.setFillColor(gray: 0.5, alpha: 1)
        grey.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        let picture = try XCTUnwrap(grey.makeImage())

        let soft = try XCTUnwrap(picture.softened(toSide: 20, sigma: 2))

        XCTAssertEqual(soft.width, 20)
        XCTAssertEqual(soft.height, 10)
    }
}
