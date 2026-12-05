import Accelerate
import CoreGraphics

extension CGImage {
    nonisolated func softened(toSide side: CGFloat? = nil, sigma: CGFloat) -> CGImage? {
        let scale = side.map { min($0 / CGFloat(max(width, height, 1)), 1) } ?? 1
        let kernel = UInt32((3 * sigma * sigma + 1).squareRoot().rounded()) | 1
        guard let format = vImage_CGImageFormat(bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)),
              var source = try? vImage_Buffer(cgImage: self, format: format) else { return nil }
        defer { source.free() }
        var picture = source
        if scale < 1 {
            guard var small = try? vImage_Buffer(width: max(Int((CGFloat(width) * scale).rounded()), 1), height: max(Int((CGFloat(height) * scale).rounded()), 1), bitsPerPixel: format.bitsPerPixel) else { return nil }
            vImageScale_ARGB8888(&source, &small, nil, vImage_Flags(kvImageHighQualityResampling))
            source.free()
            source = small
            picture = small
        }
        guard var spread = try? vImage_Buffer(width: Int(picture.width), height: Int(picture.height), bitsPerPixel: format.bitsPerPixel) else { return nil }
        defer { spread.free() }
        vImageTentConvolve_ARGB8888(&picture, &spread, nil, 0, 0, kernel, kernel, nil, vImage_Flags(kvImageEdgeExtend))
        vImageTentConvolve_ARGB8888(&spread, &picture, nil, 0, 0, kernel, kernel, nil, vImage_Flags(kvImageEdgeExtend))
        return try? picture.createCGImage(format: format)
    }
}
