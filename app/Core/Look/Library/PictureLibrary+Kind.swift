import CoreGraphics
import Foundation
import ImageIO

extension PictureLibrary {
    private static let side = 64
    private static let clearShare = 0.02

    public static func readKind(of picture: URL) -> Kind? {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil), CGImageSourceGetCount(source) > 0 else { return nil }
        if CGImageSourceGetCount(source) > 1, picture.pathExtension.lowercased() != "heic" { return .stickers }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side] as [CFString: Any]
        guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return isCutOut(small) ? .stickers : .pictures
    }

    private static func isCutOut(_ image: CGImage) -> Bool {
        let (width, height) = (image.width, image.height)
        var alphas = [UInt8](repeating: 0, count: width * height)
        let isDrawn = alphas.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return isDrawn && Double(alphas.count { $0 < 128 }) > Double(alphas.count) * clearShare
    }
}
