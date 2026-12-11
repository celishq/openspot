import ImageIO
import XCTest

enum TestPicture {
    static func png(width: Int, height: Int, seeThrough: Bool = false) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let pixels = try XCTUnwrap(context.data).bindMemory(to: UInt8.self, capacity: width * height * 4)
        var seed: UInt32 = 7
        for index in 0..<(width * height) {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let alpha: UInt8 = seeThrough && index % width < width / 2 ? 0 : 255
            let shade = (index % width) * 200 / width + Int(seed >> 27)
            for channel in 0..<3 { pixels[index * 4 + channel] = alpha == 0 ? 0 : UInt8(truncatingIfNeeded: shade + channel * 20) }
            pixels[index * 4 + 3] = alpha
        }
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    static func read(_ bytes: Data) -> (type: String?, width: Int?) {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return (nil, nil) }
        return (CGImageSourceGetType(source) as String?, CGImageSourceCreateImageAtIndex(source, 0, nil)?.width)
    }
}
