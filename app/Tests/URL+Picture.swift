import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest

extension URL {
    func writePicture(width: Int = 64, height: Int = 48, kind: UTType = .png) throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.2, green: 0.6, blue: 0.7, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let target = try XCTUnwrap(CGImageDestinationCreateWithURL(self as CFURL, kind.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(target, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(target))
    }
}
